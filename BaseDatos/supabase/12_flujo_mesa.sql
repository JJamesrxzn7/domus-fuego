/* =========================================================================
   12 · Flujo de mesa: comanda primero, factura al final (2026-12-07)

   Como se trabaja en Domus Fuego:
     1. Se abre la cuenta de la mesa (factura en estado ABI, ej. "Mesa 4").
     2. Se agregan los platos y bebidas que piden.
     3. "Enviar a cocina/barra" (sp_factura_enviar): solo lo que aún no se
        envió. Descuenta el inventario (FEFO), fija el costo de esas líneas
        y crea una comanda nueva por área. Cada ronda es una comanda.
     4. El cliente pide más: se agrega y se vuelve a enviar.
     5. Al irse se cobra (sp_factura_cobrar): cliente o consumidor final,
        forma de pago y fecha del cobro; la factura pasa a APR y se crea el
        asiento. No se cobra si quedó algo sin enviar.

   Estado de cada línea (proxfac.estado_pxf):
     ABI = anotada, aún no enviada · APR = enviada a cocina/barra · ANU = anulada
   Reglas:
     - Solo se quitan líneas no enviadas.
     - Una cuenta con productos ya enviados no se anula: se cobra.
     - Si se cancela una comanda (PEN/PRE) de una cuenta abierta, sus líneas
       se anulan y dejan de cobrarse. El inventario ya descontado no vuelve
       (queda en el kárdex como salida de la venta).

   Se puede ejecutar varias veces. También queda en 04, 06 y en el script
   completo para instalaciones nuevas.
   ========================================================================= */

-- Varias comandas por área en la misma cuenta (una por ronda).
alter table comandas drop constraint if exists uq_comandas;
create index if not exists ix_comandas_factura on comandas (id_factura);

/* -------------------------------------------------------------------------
   Enviar a cocina/barra lo pendiente de la cuenta. Devuelve cuántas líneas
   se enviaron.
   ------------------------------------------------------------------------- */
create or replace function sp_factura_enviar(p_id_factura char(10), p_id_usuario char(10) default null)
returns int
language plpgsql volatile set search_path = public as $$
declare
    v_factura    record;
    v_req        record;
    v_area       record;
    v_id_comanda char(10);
    v_lineas     int;
    v_ronda      int;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_fac, fac_descripcion into v_factura from facturas where id_factura = p_id_factura for update;
    if v_factura.estado_fac is distinct from 'ABI' then
        raise exception 'Solo se envían productos de cuentas abiertas (ABI).';
    end if;
    select count(*) into v_lineas from proxfac where id_factura = p_id_factura and estado_pxf = 'ABI';
    if v_lineas = 0 then
        raise exception 'No hay productos nuevos para enviar.';
    end if;

    -- 1. Inventario FEFO de lo que se envía ahora (agregado por insumo, en orden de id)
    for v_req in
        select q.id_insumo, sum(q.cantidad) as total
        from fn_factura_requerimientos(p_id_factura) q
        join proxfac l on l.id_factura = p_id_factura and l.pxf_linea = q.pxf_linea and l.estado_pxf = 'ABI'
        group by q.id_insumo
        order by q.id_insumo
    loop
        perform fn_consumir_fefo(v_req.id_insumo, v_req.total, 'VEN', p_id_factura);
    end loop;

    -- 2. Costo de cada línea enviada con el costo real de esta salida (movimientos de esta transacción)
    update proxfac l
    set estado_pxf = 'APR',
        pxf_costo = coalesce((
            select round(sum(q.cantidad * u.costo_unitario), 2)
            from fn_factura_requerimientos(p_id_factura) q
            join (
                select m.id_insumo, sum(-m.mov_cantidad * m.mov_costo_unitario) / sum(-m.mov_cantidad) as costo_unitario
                from movimientos_inventario m
                where m.mov_documento = p_id_factura and m.mov_tipo = 'VEN' and m.mov_fechahora = now()
                group by m.id_insumo
            ) u on u.id_insumo = q.id_insumo
            where q.pxf_linea = l.pxf_linea), 0)
    where l.id_factura = p_id_factura and l.estado_pxf = 'ABI';

    -- 3. Una comanda nueva por área con lo recién enviado (los productos sin preparación no generan comanda)
    for v_area in
        select p.pro_area_preparacion as area, count(*) as lineas
        from proxfac l
        join productos_menu p on p.id_producto = l.id_producto
        where l.id_factura = p_id_factura and l.estado_pxf = 'APR' and p.pro_requiere_preparacion
          and not exists (select 1 from proxcom c where c.id_factura = l.id_factura and c.pxf_linea = l.pxf_linea)
        group by p.pro_area_preparacion
    loop
        select count(*) + 1 into v_ronda from comandas where id_factura = p_id_factura and com_area = v_area.area;
        insert into comandas (id_factura, com_area, com_descripcion, com_num_produc, estado_com)
        values (p_id_factura, v_area.area,
                left(case v_area.area when 'COC' then 'Cocina · ' else 'Barra · ' end
                     || coalesce(nullif(trim(v_factura.fac_descripcion), ''), p_id_factura)
                     || case when v_ronda > 1 then ' · ronda ' || v_ronda else '' end, 60),
                v_area.lineas, 'PEN')
        returning id_comanda into v_id_comanda;

        insert into proxcom (id_comanda, id_factura, pxf_linea, id_producto, pxc_cantidad, pxc_motivo, estado_pxc)
        select v_id_comanda, l.id_factura, l.pxf_linea, l.id_producto, l.pxf_cantidad, l.pxf_observacion, 'PEN'
        from proxfac l
        join productos_menu p on p.id_producto = l.id_producto
        where l.id_factura = p_id_factura and l.estado_pxf = 'APR'
          and p.pro_requiere_preparacion and p.pro_area_preparacion = v_area.area
          and not exists (select 1 from proxcom c where c.id_factura = l.id_factura and c.pxf_linea = l.pxf_linea);
    end loop;

    -- 4. Costo acumulado de la cuenta
    update facturas
    set fac_costo_total = (select coalesce(sum(pxf_costo), 0) from proxfac where id_factura = p_id_factura and estado_pxf in ('APR', 'ANU'))
    where id_factura = p_id_factura;

    return v_lineas;
end;
$$;

/* -------------------------------------------------------------------------
   Cobrar: fija cliente (o consumidor final), forma de pago y fecha del cobro,
   y aprueba. Los parámetros vacíos conservan lo que ya tenía la cuenta.
   ------------------------------------------------------------------------- */
create or replace function sp_factura_cobrar(
    p_id_factura char(10), p_id_cliente char(10) default null, p_formapago varchar default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_fac from facturas where id_factura = p_id_factura for update) is distinct from 'ABI' then
        raise exception 'Solo se cobran cuentas abiertas (ABI).';
    end if;
    update facturas
    set id_cliente    = coalesce(p_id_cliente, id_cliente),
        fac_formapago = coalesce(upper(nullif(trim(p_formapago), '')), fac_formapago),
        fac_fecha     = now()
    where id_factura = p_id_factura;
    perform sp_factura_aprobar(p_id_factura, p_id_usuario);
end;
$$;

/* -------------------------------------------------------------------------
   Quitar una línea: solo si aún no se envió.
   ------------------------------------------------------------------------- */
create or replace function sp_factura_quitar_linea(p_id_factura char(10), p_linea smallint, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_estado char(3);
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_fac from facturas where id_factura = p_id_factura for update) is distinct from 'ABI' then
        raise exception 'Solo se quitan productos de facturas en estado Abierto (ABI).';
    end if;
    select estado_pxf into v_estado from proxfac where id_factura = p_id_factura and pxf_linea = p_linea;
    if v_estado is null then
        raise exception 'La línea % no existe en la factura %.', p_linea, p_id_factura;
    end if;
    if v_estado <> 'ABI' then
        raise exception 'Ese producto ya se envió a cocina o barra: para quitarlo, cancela su comanda.';
    end if;
    delete from proxfac where id_factura = p_id_factura and pxf_linea = p_linea;
end;
$$;

/* -------------------------------------------------------------------------
   Estados de la factura.
   ABI -> APR (cobro): todo debe estar enviado; inventario y comandas ya se
                       hicieron al enviar. Aquí: costo total y asiento.
   ABI -> ANU: solo si no se envió nada a cocina/barra.
   ------------------------------------------------------------------------- */
create or replace function fn_trg_facturas_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_asiento char(10);
    v_costo      numeric;
    v_cta_cobro  varchar(40);
begin
    if old.estado_fac = new.estado_fac then
        return new;
    end if;

    if old.estado_fac = 'ABI' and new.estado_fac = 'APR' then
        if not exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf <> 'ANU') then
            raise exception 'La factura % no tiene productos.', new.id_factura;
        end if;
        if exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf = 'ABI') then
            raise exception 'Hay productos sin enviar a cocina o barra: envíalos o quítalos antes de cobrar.';
        end if;

        select coalesce(sum(pxf_costo), 0) into v_costo
        from proxfac where id_factura = new.id_factura and estado_pxf in ('APR', 'ANU');
        new.fac_costo_total := v_costo;

        -- Asiento contable de la venta
        v_cta_cobro := case new.fac_formapago
                           when 'EFECTIVO' then 'CTA_CAJA'
                           when 'CREDITO' then 'CTA_CLIENTES'
                           else 'CTA_BANCOS' end;
        v_id_asiento := fn_asiento_generar('Venta ' || new.id_factura, 'VEN', new.id_factura);
        perform fn_asiento_linea(v_id_asiento, v_cta_cobro, new.fac_total, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_VENTAS', 0, new.fac_subtotal - new.fac_descuento);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IVA_VENTAS', 0, new.fac_iva);
        perform fn_asiento_linea(v_id_asiento, 'CTA_COSTO_VENTAS', v_costo, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', 0, v_costo);

    elsif old.estado_fac = 'ABI' and new.estado_fac = 'ANU' then
        if exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf = 'APR') then
            raise exception 'Ya se enviaron productos a cocina o barra: la cuenta se cobra. Si algo no se sirvió, cancela su comanda.';
        end if;
        update proxfac set estado_pxf = 'ANU' where id_factura = new.id_factura;
    else
        raise exception 'Transición de estado no permitida en la factura %: % -> %.', new.id_factura, old.estado_fac, new.estado_fac;
    end if;
    return new;
end;
$$;

/* -------------------------------------------------------------------------
   Estados de la comanda. Al cancelar una comanda de una cuenta abierta, sus
   líneas se anulan y la cuenta se recalcula (el descuento se ajusta si ya no
   cabe en el nuevo subtotal).
   ------------------------------------------------------------------------- */
create or replace function fn_trg_comandas_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_subtotal numeric;
begin
    if old.estado_com = new.estado_com then
        return new;
    end if;

    if old.estado_com = 'PEN' and new.estado_com = 'PRE' then
        update proxcom set estado_pxc = 'PRE' where id_comanda = new.id_comanda and estado_pxc = 'PEN';
    elsif old.estado_com in ('PEN', 'PRE') and new.estado_com = 'ENT' then
        update proxcom
        set estado_pxc = 'ENT',
            pxc_qty_entregada = case when pxc_qty_entregada = 0 then pxc_cantidad else pxc_qty_entregada end
        where id_comanda = new.id_comanda and estado_pxc in ('PEN', 'PRE');
        new.com_fecha_despacho := now();
    elsif old.estado_com in ('PEN', 'PRE') and new.estado_com = 'CAN' then
        update proxcom set estado_pxc = 'CAN' where id_comanda = new.id_comanda;
        if (select estado_fac from facturas where id_factura = new.id_factura for update) = 'ABI' then
            update proxfac l set estado_pxf = 'ANU'
            where l.id_factura = new.id_factura
              and l.pxf_linea in (select c.pxf_linea from proxcom c where c.id_comanda = new.id_comanda);
            select coalesce(sum(pxf_subtotal), 0) into v_subtotal
            from proxfac where id_factura = new.id_factura and estado_pxf <> 'ANU';
            update facturas
            set fac_descuento   = case when fac_descuento >= v_subtotal then 0 else fac_descuento end,
                fac_subtotal    = v_subtotal,
                fac_costo_total = (select coalesce(sum(pxf_costo), 0) from proxfac where id_factura = new.id_factura and estado_pxf in ('APR', 'ANU'))
            where id_factura = new.id_factura;
        end if;
    else
        raise exception 'Transición de estado no permitida en la comanda %: % -> %.', new.id_comanda, old.estado_com, new.estado_com;
    end if;
    return new;
end;
$$;

-- Permisos de las funciones nuevas: igual que el resto (07_seguridad_rls.sql).
do $$
declare
    v_funcion text;
begin
    foreach v_funcion in array array[
        'sp_factura_enviar(char, char)',
        'sp_factura_cobrar(char, char, varchar, char)'] loop
        execute format('revoke execute on function %s from public', v_funcion);
        if exists (select 1 from pg_roles where rolname = 'anon') then
            execute format('revoke execute on function %s from anon', v_funcion);
        end if;
        if exists (select 1 from pg_roles where rolname = 'authenticated') then
            execute format('grant execute on function %s to authenticated', v_funcion);
        end if;
        if exists (select 1 from pg_roles where rolname = 'service_role') then
            execute format('grant execute on function %s to service_role', v_funcion);
        end if;
    end loop;
end;
$$;
