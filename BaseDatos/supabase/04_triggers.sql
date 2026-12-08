/* =========================================================================
   DOMUS FUEGO - Script 04: TRIGGERS
   Reglas de negocio que se disparan con los cambios de estado:
   - OC aprobada        -> recepción pendiente + asiento contable
   - Recepción recibida -> conversión de unidades + lotes (FEFO) + kárdex
   - Venta aprobada     -> descuento FEFO por receta y modificadores,
                           comandas para Cocina/Barra + asiento contable
   - Ajuste aprobado    -> mermas/caducidad por lote + asiento contable
   - Producción         -> consume insumos básicos y crea lote de la sub-receta
   - Rol de pagos       -> asiento contable
   - Asiento aprobado   -> validación de partida doble + mayorización
   Al final: auditoría CRUD de todas las tablas.
   ========================================================================= */

/* =========================================================================
   TOTALES DE CABECERAS
   ========================================================================= */

-- IVA y total de la OC a partir del subtotal.
create or replace function fn_trg_compras_totales()
returns trigger language plpgsql set search_path = public as $$
begin
    new.oc_iva := round(new.oc_subtotal * fn_parametro('IVA_TARIFA')::numeric, 2);
    new.oc_total := new.oc_subtotal + new.oc_iva;
    return new;
end;
$$;

drop trigger if exists trg_compras_totales on compras;
create trigger trg_compras_totales
before insert or update of oc_subtotal on compras
for each row execute function fn_trg_compras_totales();

create or replace function fn_trg_insxoc_subtotal()
returns trigger language plpgsql set search_path = public as $$
begin
    new.ixo_subtotal := round(new.ixo_cantidad * new.ixo_valor, 2);
    return new;
end;
$$;

drop trigger if exists trg_insxoc_subtotal on insxoc;
create trigger trg_insxoc_subtotal
before insert or update of ixo_cantidad, ixo_valor on insxoc
for each row execute function fn_trg_insxoc_subtotal();

create or replace function fn_trg_insxoc_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_compra char(10) := case when tg_op = 'DELETE' then old.id_compra else new.id_compra end;
begin
    update compras
    set oc_subtotal = (select coalesce(sum(ixo_subtotal), 0) from insxoc
                       where id_compra = v_id_compra and estado_ixo <> 'ANU')
    where id_compra = v_id_compra;
    return null;
end;
$$;

drop trigger if exists trg_insxoc_recalcular on insxoc;
create trigger trg_insxoc_recalcular
after insert or delete or update of ixo_cantidad, ixo_valor on insxoc
for each row execute function fn_trg_insxoc_recalcular();

-- IVA y total de la factura a partir de subtotal y descuento.
create or replace function fn_trg_facturas_totales()
returns trigger language plpgsql set search_path = public as $$
begin
    new.fac_iva := round((new.fac_subtotal - new.fac_descuento) * fn_parametro('IVA_TARIFA')::numeric, 2);
    new.fac_total := (new.fac_subtotal - new.fac_descuento) + new.fac_iva;
    return new;
end;
$$;

drop trigger if exists trg_facturas_totales on facturas;
create trigger trg_facturas_totales
before insert or update of fac_subtotal, fac_descuento on facturas
for each row execute function fn_trg_facturas_totales();

create or replace function fn_trg_proxfac_subtotal()
returns trigger language plpgsql set search_path = public as $$
begin
    new.pxf_subtotal := round(new.pxf_cantidad * new.pxf_precio, 2);
    return new;
end;
$$;

drop trigger if exists trg_proxfac_subtotal on proxfac;
create trigger trg_proxfac_subtotal
before insert or update of pxf_cantidad, pxf_precio on proxfac
for each row execute function fn_trg_proxfac_subtotal();

create or replace function fn_trg_proxfac_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_factura char(10) := case when tg_op = 'DELETE' then old.id_factura else new.id_factura end;
begin
    update facturas
    set fac_subtotal = (select coalesce(sum(pxf_subtotal), 0) from proxfac
                        where id_factura = v_id_factura and estado_pxf <> 'ANU')
    where id_factura = v_id_factura;
    return null;
end;
$$;

drop trigger if exists trg_proxfac_recalcular on proxfac;
create trigger trg_proxfac_recalcular
after insert or delete or update of pxf_cantidad, pxf_precio on proxfac
for each row execute function fn_trg_proxfac_recalcular();

/* =========================================================================
   COMPRAS: APROBACIÓN / ANULACIÓN DE LA ORDEN DE COMPRA
   ========================================================================= */
create or replace function fn_trg_compras_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_recibo  char(10);
    v_id_asiento char(10);
    v_lineas     int;
begin
    if old.estado_oc = new.estado_oc then
        return new;
    end if;

    if old.estado_oc = 'ABI' and new.estado_oc = 'APR' then
        select count(*) into v_lineas from insxoc where id_compra = new.id_compra and estado_ixo <> 'ANU';
        if v_lineas = 0 then
            raise exception 'La orden de compra % no tiene insumos.', new.id_compra;
        end if;

        update insxoc set estado_ixo = 'APR' where id_compra = new.id_compra and estado_ixo = 'ABI';

        -- 1. Recepción pendiente para Bodega con el detalle a recibir
        insert into recepciones (id_compra, rec_descripcion, rec_num_produc, estado_rec)
        values (new.id_compra, 'Recepción de ' || new.id_compra, v_lineas, 'PEN')
        returning id_recibo into v_id_recibo;

        insert into insxrec (id_recibo, id_insumo, id_um_compra, ixr_cantidad, estado_ixr)
        select v_id_recibo, id_insumo, id_um_compra, ixo_cantidad, 'PEN'
        from insxoc where id_compra = new.id_compra and estado_ixo = 'APR';

        -- 2. Asiento contable: Inventario + IVA compras (DEBE) contra Proveedores (HABER)
        v_id_asiento := fn_asiento_generar('Compra ' || new.id_compra, 'COM', new.id_compra);
        perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', new.oc_subtotal, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IVA_COMPRAS', new.oc_iva, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_PROVEEDORES', 0, new.oc_total);

    elsif old.estado_oc = 'ABI' and new.estado_oc = 'ANU' then
        update insxoc set estado_ixo = 'ANU' where id_compra = new.id_compra;
    else
        raise exception 'Transición de estado no permitida en la OC %: % -> %.', new.id_compra, old.estado_oc, new.estado_oc;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_compras_estado on compras;
create trigger trg_compras_estado
before update of estado_oc on compras
for each row execute function fn_trg_compras_estado();

/* =========================================================================
   RECEPCIONES: INGRESO A BODEGA -> CONVERSIÓN DE UNIDADES Y LOTES
   Cantidad_Base = Cantidad_Recibida x factor_conversion
   Costo por unidad base = Valor unitario de compra / factor_conversion
   ========================================================================= */
create or replace function fn_trg_recepciones_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_linea    record;
    v_factor   numeric;
    v_recibidas int := 0;
    v_faltan    text;
begin
    if old.estado_rec = new.estado_rec then
        return new;
    end if;

    if old.estado_rec = 'PEN' and new.estado_rec = 'REC' then
        -- Cada insumo se registra antes de confirmar: lo que llegó, o 0 con el motivo.
        -- Así nada queda cancelado sin que bodega lo haya dicho.
        select string_agg(trim(i.ins_descripcion), ', ' order by i.ins_descripcion) into v_faltan
        from insxrec r
        join insumos i on i.id_insumo = r.id_insumo
        where r.id_recibo = new.id_recibo and r.estado_ixr = 'PEN'
          and coalesce(r.ixr_qty_recibida, 0) = 0 and coalesce(trim(r.ixr_motivo), '') = '';
        if v_faltan is not null then
            raise exception 'Falta registrar lo recibido de: %. Si algo no llegó, regístralo con 0 y el motivo.', v_faltan;
        end if;

        for v_linea in
            select r.id_insumo, r.id_um_compra, r.ixr_qty_recibida, r.ixr_lote_proveedor, r.ixr_fecha_caducidad,
                   o.ixo_valor, i.ins_descripcion, i.ins_es_perecedero
            from insxrec r
            join recepciones rc on rc.id_recibo = r.id_recibo
            join insxoc o on o.id_compra = rc.id_compra and o.id_insumo = r.id_insumo
            join insumos i on i.id_insumo = r.id_insumo
            where r.id_recibo = new.id_recibo and r.estado_ixr = 'PEN' and r.ixr_qty_recibida > 0
            order by r.id_insumo
        loop
            if v_linea.ins_es_perecedero and v_linea.ixr_fecha_caducidad is null then
                raise exception 'El insumo perecedero "%" requiere fecha de caducidad.', trim(v_linea.ins_descripcion);
            end if;
            v_factor := fn_factor_conversion(v_linea.id_insumo, v_linea.id_um_compra);
            perform fn_crear_lote(
                v_linea.id_insumo, 'REC',
                round(v_linea.ixr_qty_recibida * v_factor, 2),
                v_linea.ixo_valor / v_factor,
                v_linea.ixr_fecha_caducidad,
                new.id_recibo, null, v_linea.ixr_lote_proveedor, new.id_recibo);
            v_recibidas := v_recibidas + 1;
        end loop;

        if v_recibidas = 0 then
            raise exception 'En la recepción % no llegó ningún insumo: en vez de confirmarla, cancélala.', trim(new.id_recibo);
        end if;

        update insxrec
        set estado_ixr = case when ixr_qty_recibida > 0 then 'REC' else 'CAN' end
        where id_recibo = new.id_recibo and estado_ixr = 'PEN';

        new.rec_num_produc := v_recibidas;
        new.rec_fechahora := now();

    elsif old.estado_rec = 'PEN' and new.estado_rec = 'CAN' then
        update insxrec set estado_ixr = 'CAN' where id_recibo = new.id_recibo;
    else
        raise exception 'Transición de estado no permitida en la recepción %: % -> %.', new.id_recibo, old.estado_rec, new.estado_rec;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_recepciones_estado on recepciones;
create trigger trg_recepciones_estado
before update of estado_rec on recepciones
for each row execute function fn_trg_recepciones_estado();

/* =========================================================================
   LOTES -> STOCK Y COSTO PROMEDIO DEL INSUMO
   INSUMO (costo) -> COSTO DE RECETA DE LOS PLATOS QUE LO USAN
   ========================================================================= */
create or replace function fn_trg_lotes_sync()
returns trigger language plpgsql set search_path = public as $$
begin
    perform fn_recalcular_insumo(new.id_insumo);
    return null;
end;
$$;

drop trigger if exists trg_lotes_sync on lotes_insumos;
create trigger trg_lotes_sync
after insert or update of lot_qty_disponible, lot_costo_unitario, estado_lot on lotes_insumos
for each row execute function fn_trg_lotes_sync();

create or replace function fn_trg_insumos_costo()
returns trigger language plpgsql set search_path = public as $$
begin
    update productos_menu p
    set pro_costo_receta = fn_costo_receta(p.id_producto)
    where p.id_producto in (select r.id_producto from recetas r where r.id_insumo = new.id_insumo);
    return null;
end;
$$;

drop trigger if exists trg_insumos_costo on insumos;
create trigger trg_insumos_costo
after update of ins_costo_promedio on insumos
for each row
when (old.ins_costo_promedio is distinct from new.ins_costo_promedio)
execute function fn_trg_insumos_costo();

create or replace function fn_trg_recetas_costo()
returns trigger language plpgsql set search_path = public as $$
begin
    if tg_op in ('UPDATE', 'DELETE') then
        update productos_menu set pro_costo_receta = fn_costo_receta(id_producto) where id_producto = old.id_producto;
    end if;
    if tg_op in ('INSERT', 'UPDATE') then
        update productos_menu set pro_costo_receta = fn_costo_receta(id_producto) where id_producto = new.id_producto;
    end if;
    return null;
end;
$$;

drop trigger if exists trg_recetas_costo on recetas;
create trigger trg_recetas_costo
after insert or update or delete on recetas
for each row execute function fn_trg_recetas_costo();

/* =========================================================================
   AJUSTES DE INVENTARIO (mermas, caducidad, daño, robo, conteo)
   Pérdida: DEBE Pérdida por deterioro/merma | HABER Inventario
   Sobrante (conteo): DEBE Inventario | HABER Otros ingresos
   ========================================================================= */
create or replace function fn_trg_ajustes_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_linea      record;
    v_lote       record;
    v_nuevo      numeric;
    v_perdida    numeric := 0;
    v_sobrante   numeric := 0;
    v_lineas     int := 0;
    v_id_asiento char(10);
begin
    if old.estado_aju = new.estado_aju then
        return new;
    end if;

    if old.estado_aju = 'ABI' and new.estado_aju = 'APR' then
        for v_linea in
            select id_lote, id_insumo, ixa_cantidad, ixa_tipo_motivo
            from insxaju
            where id_ajuste = new.id_ajuste and estado_ixa = 'ABI'
            order by id_insumo, id_lote
        loop
            select id_lote, lot_qty_disponible, lot_costo_unitario, estado_lot into v_lote
            from lotes_insumos where id_lote = v_linea.id_lote
            for update;

            if v_lote.estado_lot = 'CAD' then
                raise exception 'El lote % ya fue dado de baja por caducidad.', v_linea.id_lote;
            end if;
            v_nuevo := v_lote.lot_qty_disponible + v_linea.ixa_cantidad;
            if v_nuevo < 0 then
                raise exception 'El lote % solo tiene % disponibles; no se puede ajustar %.',
                    v_linea.id_lote, v_lote.lot_qty_disponible, v_linea.ixa_cantidad;
            end if;

            update lotes_insumos
            set lot_qty_disponible = v_nuevo,
                estado_lot = case
                    when v_linea.ixa_tipo_motivo = 'CADUCIDAD' and v_nuevo = 0 then 'CAD'
                    when v_nuevo = 0 then 'AGO'
                    else 'ACT' end
            where id_lote = v_linea.id_lote;

            update insxaju
            set ixa_qty_ajustada = v_nuevo, estado_ixa = 'APR'
            where id_ajuste = new.id_ajuste and id_lote = v_linea.id_lote;

            insert into movimientos_inventario (id_insumo, id_lote, mov_tipo, mov_documento, mov_cantidad, mov_costo_unitario)
            values (v_linea.id_insumo, v_linea.id_lote, 'AJU', new.id_ajuste, v_linea.ixa_cantidad, v_lote.lot_costo_unitario);

            if v_linea.ixa_cantidad < 0 then
                v_perdida := v_perdida + abs(v_linea.ixa_cantidad) * v_lote.lot_costo_unitario;
            else
                v_sobrante := v_sobrante + v_linea.ixa_cantidad * v_lote.lot_costo_unitario;
            end if;
            v_lineas := v_lineas + 1;
        end loop;

        if v_lineas = 0 then
            raise exception 'El ajuste % no tiene lotes para ajustar.', new.id_ajuste;
        end if;
        new.aju_num_produc := v_lineas;

        v_perdida := round(v_perdida, 2);
        v_sobrante := round(v_sobrante, 2);
        if v_perdida > 0 or v_sobrante > 0 then
            v_id_asiento := fn_asiento_generar('Ajuste de inventario ' || new.id_ajuste, 'AJU', new.id_ajuste);
            perform fn_asiento_linea(v_id_asiento, 'CTA_PERDIDA_INVENTARIO', v_perdida, 0);
            perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', 0, v_perdida);
            perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', v_sobrante, 0);
            perform fn_asiento_linea(v_id_asiento, 'CTA_OTROS_INGRESOS', 0, v_sobrante);
        end if;

    elsif old.estado_aju = 'ABI' and new.estado_aju = 'ANU' then
        update insxaju set estado_ixa = 'ANU' where id_ajuste = new.id_ajuste;
    else
        raise exception 'Transición de estado no permitida en el ajuste %: % -> %.', new.id_ajuste, old.estado_aju, new.estado_aju;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_ajustes_estado on ajustes;
create trigger trg_ajustes_estado
before update of estado_aju on ajustes
for each row execute function fn_trg_ajustes_estado();

/* =========================================================================
   PRODUCCIÓN DE SUB-RECETAS (guacamole, pico de gallo, sirope...)
   Consume insumos básicos por FEFO y crea un lote nuevo de la sub-receta
   con el costo real de lo consumido.
   ========================================================================= */
create or replace function fn_trg_producciones_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_insumo record;
    v_ing    record;
    v_factor numeric;
    v_costo  numeric := 0;
    v_lineas int := 0;
begin
    if old.estado_prd = new.estado_prd then
        return new;
    end if;

    if old.estado_prd = 'ABI' and new.estado_prd = 'APR' then
        select ins_descripcion, ins_es_subreceta, ins_rendimiento_receta, ins_dias_vida_util, ins_es_perecedero
        into v_insumo
        from insumos where id_insumo = new.id_insumo;

        if not v_insumo.ins_es_subreceta then
            raise exception '"%" no es una sub-receta.', trim(v_insumo.ins_descripcion);
        end if;

        v_factor := new.prd_cantidad / v_insumo.ins_rendimiento_receta;

        for v_ing in
            select id_insumo, rsu_cantidad, rsu_porcentaje_merma
            from recetas_subreceta where id_subreceta = new.id_insumo
            order by id_insumo
        loop
            v_costo := v_costo + fn_consumir_fefo(
                v_ing.id_insumo,
                v_ing.rsu_cantidad * (1 + v_ing.rsu_porcentaje_merma / 100) * v_factor,
                'PRC', new.id_produccion);
            v_lineas := v_lineas + 1;
        end loop;

        if v_lineas = 0 then
            raise exception 'La sub-receta "%" no tiene ingredientes definidos.', trim(v_insumo.ins_descripcion);
        end if;

        if new.prd_fecha_caducidad is null and v_insumo.ins_dias_vida_util is not null then
            new.prd_fecha_caducidad := fn_hoy() + v_insumo.ins_dias_vida_util;
        end if;
        if v_insumo.ins_es_perecedero and new.prd_fecha_caducidad is null then
            raise exception 'La producción de "%" requiere fecha de caducidad.', trim(v_insumo.ins_descripcion);
        end if;

        new.prd_costo_total := round(v_costo, 2);
        perform fn_crear_lote(new.id_insumo, 'PRD', new.prd_cantidad, v_costo / new.prd_cantidad,
                              new.prd_fecha_caducidad, null, new.id_produccion, null, new.id_produccion);

    elsif old.estado_prd = 'ABI' and new.estado_prd = 'ANU' then
        null;
    else
        raise exception 'Transición de estado no permitida en la producción %: % -> %.', new.id_produccion, old.estado_prd, new.estado_prd;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_producciones_estado on producciones;
create trigger trg_producciones_estado
before update of estado_prd on producciones
for each row execute function fn_trg_producciones_estado();

/* =========================================================================
   VENTAS: APROBACIÓN DE LA FACTURA
   1. Descuento FEFO de cada insumo (receta x cantidad + modificadores).
      Los insumos se procesan en orden de id para evitar bloqueos cruzados.
   2. Costo real por línea (desde el kárdex).
   3. Comandas para Cocina y Barra.
   4. Asiento: Caja/Bancos/Clientes (DEBE) | Ventas + IVA (HABER)
               Costo de ventas (DEBE)      | Inventario (HABER)
   ========================================================================= */

-- Insumos que requiere cada línea de una factura (receta + modificadores, con merma).
create or replace function fn_factura_requerimientos(p_id_factura char(10))
returns table (pxf_linea smallint, id_insumo char(10), cantidad numeric)
language sql
stable
set search_path = public
as $$
    select l.pxf_linea, r.id_insumo, l.pxf_cantidad * r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100)
    from proxfac l
    join recetas r on r.id_producto = l.id_producto
    where l.id_factura = p_id_factura and l.estado_pxf <> 'ANU'
    union all
    select l.pxf_linea, mi.id_insumo, l.pxf_cantidad * mi.mxi_cantidad * (1 + mi.mxi_porcentaje_merma / 100)
    from proxfac l
    join proxfacxmod m on m.id_factura = l.id_factura and m.pxf_linea = l.pxf_linea
    join modificadoresxinsumos mi on mi.id_modificador = m.id_modificador
    where l.id_factura = p_id_factura and l.estado_pxf <> 'ANU';
$$;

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

drop trigger if exists trg_facturas_estado on facturas;
create trigger trg_facturas_estado
before update of estado_fac on facturas
for each row execute function fn_trg_facturas_estado();

/* =========================================================================
   COMANDAS: PEN -> PRE (en preparación) -> ENT (entregada) | CAN
   ========================================================================= */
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

drop trigger if exists trg_comandas_estado on comandas;
create trigger trg_comandas_estado
before update of estado_com on comandas
for each row execute function fn_trg_comandas_estado();

/* =========================================================================
   RESERVAS
   PEN -> CNF (confirmada) -> ASI (asistió) | NAS (no asistió)
   PEN/CNF -> CAN (cancelada)
   ========================================================================= */
create or replace function fn_trg_reservas_validar()
returns trigger language plpgsql set search_path = public as $$
begin
    new.res_nombre_contacto := trim(new.res_nombre_contacto);
    new.res_telefono := trim(new.res_telefono);
    if tg_op = 'INSERT' and new.res_fecha < fn_hoy() then
        raise exception 'La fecha de la reserva no puede ser anterior a hoy.';
    end if;

    if tg_op = 'UPDATE' and old.estado_res <> new.estado_res then
        if not ((old.estado_res = 'PEN' and new.estado_res in ('CNF', 'CAN', 'ASI', 'NAS')) or
                (old.estado_res = 'CNF' and new.estado_res in ('CAN', 'ASI', 'NAS'))) then
            raise exception 'Transición de estado no permitida en la reserva %: % -> %.', new.id_reserva, old.estado_res, new.estado_res;
        end if;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_reservas_validar on reservas;
create trigger trg_reservas_validar
before insert or update on reservas
for each row execute function fn_trg_reservas_validar();

/* =========================================================================
   TALENTO HUMANO: ROL DE PAGOS
   ========================================================================= */
create or replace function fn_trg_pagxemp_neto()
returns trigger language plpgsql set search_path = public as $$
begin
    new.pxe_valor_neto := new.pxe_sueldo + new.pxe_bonificaciones - new.pxe_descuentos;
    if new.pxe_valor_neto < 0 then
        raise exception 'Los descuentos del empleado % superan su sueldo más bonificaciones.', new.id_empleado;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_pagxemp_neto on pagxemp;
create trigger trg_pagxemp_neto
before insert or update of pxe_sueldo, pxe_bonificaciones, pxe_descuentos on pagxemp
for each row execute function fn_trg_pagxemp_neto();

create or replace function fn_trg_pagxemp_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_pago     char(10) := case when tg_op = 'DELETE' then old.id_pago else new.id_pago end;
    v_empleado char(10) := case when tg_op = 'DELETE' then old.id_empleado else new.id_empleado end;
begin
    update pagxemp
    set pxe_bonificaciones = (select coalesce(sum(bxe_valor), 0) from bonxempxpag
                              where id_pago = v_pago and id_empleado = v_empleado and estado_bxe <> 'ANU'),
        pxe_descuentos = (select coalesce(sum(dxe_valor), 0) from desxempxpag
                          where id_pago = v_pago and id_empleado = v_empleado and estado_dxe <> 'ANU')
    where id_pago = v_pago and id_empleado = v_empleado;
    return null;
end;
$$;

drop trigger if exists trg_bonxempxpag_recalcular on bonxempxpag;
create trigger trg_bonxempxpag_recalcular
after insert or delete or update of bxe_valor, estado_bxe on bonxempxpag
for each row execute function fn_trg_pagxemp_recalcular();

drop trigger if exists trg_desxempxpag_recalcular on desxempxpag;
create trigger trg_desxempxpag_recalcular
after insert or delete or update of dxe_valor, estado_dxe on desxempxpag
for each row execute function fn_trg_pagxemp_recalcular();

-- Rol aprobado: DEBE Gasto sueldos (sueldo + bonos) | HABER IESS por pagar (descuentos) + Bancos (neto)
create or replace function fn_trg_pagos_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_tot        record;
    v_id_asiento char(10);
begin
    if old.estado_pag = new.estado_pag then
        return new;
    end if;

    if old.estado_pag = 'ABI' and new.estado_pag = 'APR' then
        select count(*) as empleados,
               coalesce(sum(pxe_sueldo), 0) as sueldos, coalesce(sum(pxe_bonificaciones), 0) as bonos,
               coalesce(sum(pxe_descuentos), 0) as descuentos, coalesce(sum(pxe_valor_neto), 0) as neto
        into v_tot
        from pagxemp where id_pago = new.id_pago and estado_pxe <> 'ANU';

        if v_tot.empleados = 0 then
            raise exception 'El rol de pagos % no tiene empleados.', new.id_pago;
        end if;

        update pagxemp set estado_pxe = 'APR' where id_pago = new.id_pago and estado_pxe = 'ABI';
        update bonxempxpag set estado_bxe = 'APR' where id_pago = new.id_pago and estado_bxe = 'ABI';
        update desxempxpag set estado_dxe = 'APR' where id_pago = new.id_pago and estado_dxe = 'ABI';

        v_id_asiento := fn_asiento_generar('Nómina ' || new.id_pago || ' ' || new.pag_descripcion, 'NOM', new.id_pago);
        perform fn_asiento_linea(v_id_asiento, 'CTA_GASTO_SUELDOS', v_tot.sueldos + v_tot.bonos, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IESS_POR_PAGAR', 0, v_tot.descuentos);
        perform fn_asiento_linea(v_id_asiento, 'CTA_BANCOS', 0, v_tot.neto);

    elsif old.estado_pag = 'ABI' and new.estado_pag = 'ANU' then
        update pagxemp set estado_pxe = 'ANU' where id_pago = new.id_pago;
        update bonxempxpag set estado_bxe = 'ANU' where id_pago = new.id_pago;
        update desxempxpag set estado_dxe = 'ANU' where id_pago = new.id_pago;
    else
        raise exception 'Transición de estado no permitida en el rol de pagos %: % -> %.', new.id_pago, old.estado_pag, new.estado_pag;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_pagos_estado on pagos;
create trigger trg_pagos_estado
before update of estado_pag on pagos
for each row execute function fn_trg_pagos_estado();

/* =========================================================================
   CONTABILIDAD
   ========================================================================= */

-- Solo se registran asientos en cuentas de DETALLE y ACTIVAS.
create or replace function fn_trg_ctaxasi_validar()
returns trigger language plpgsql set search_path = public as $$
declare
    v_cuenta record;
begin
    select cue_es_detalle, estado_cue into v_cuenta from cuentas where id_cuenta = new.id_cuenta;
    if not v_cuenta.cue_es_detalle or v_cuenta.estado_cue <> 'ACT' then
        raise exception 'La cuenta % no es una cuenta de detalle activa.', new.id_cuenta;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_ctaxasi_validar on ctaxasi;
create trigger trg_ctaxasi_validar
before insert or update of id_cuenta on ctaxasi
for each row execute function fn_trg_ctaxasi_validar();

create or replace function fn_trg_ctaxasi_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id char(10) := case when tg_op = 'DELETE' then old.id_asiento else new.id_asiento end;
begin
    update asientos a
    set asi_total_debe = s.debe, asi_total_haber = s.haber
    from (select coalesce(sum(cxa_debe), 0) as debe, coalesce(sum(cxa_haber), 0) as haber
          from ctaxasi where id_asiento = v_id and estado_cxa <> 'ANU') s
    where a.id_asiento = v_id;
    return null;
end;
$$;

drop trigger if exists trg_ctaxasi_recalcular on ctaxasi;
create trigger trg_ctaxasi_recalcular
after insert or delete or update of cxa_debe, cxa_haber on ctaxasi
for each row execute function fn_trg_ctaxasi_recalcular();

-- Aprobación con verificación de partida doble y mayorización.
create or replace function fn_trg_asientos_estado()
returns trigger language plpgsql set search_path = public as $$
begin
    if old.estado_asi = new.estado_asi then
        return new;
    end if;

    if old.estado_asi in ('ABI', 'PEN', 'ERR') and new.estado_asi = 'APR' then
        if new.asi_total_debe <> new.asi_total_haber or new.asi_total_debe = 0 then
            raise exception 'Partida doble: el asiento % no cuadra (Debe % / Haber %).',
                new.id_asiento, new.asi_total_debe, new.asi_total_haber;
        end if;
        update ctaxasi set estado_cxa = 'APR' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
        perform fn_mayorizar_asiento(new.id_asiento);
    elsif old.estado_asi in ('ABI', 'PEN', 'ERR') and new.estado_asi = 'ANU' then
        update ctaxasi set estado_cxa = 'ANU' where id_asiento = new.id_asiento;
    elsif old.estado_asi in ('ABI', 'PEN') and new.estado_asi = 'ERR' then
        update ctaxasi set estado_cxa = 'ERR' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
    elsif old.estado_asi = 'ERR' and new.estado_asi = 'ABI' then
        update ctaxasi set estado_cxa = 'ABI' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
    else
        raise exception 'Transición de estado no permitida en el asiento %: % -> %.', new.id_asiento, old.estado_asi, new.estado_asi;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_asientos_estado on asientos;
create trigger trg_asientos_estado
before update of estado_asi on asientos
for each row execute function fn_trg_asientos_estado();

/* =========================================================================
   CANTIDADES ENTERAS EN UNIDADES CONTABLES Y TARIFA DE IVA VÁLIDA
   En unidades, cajas, botellas o paquetes la cantidad va en enteros; en
   kilos, libras o litros admite decimales. IVA_TARIFA: proporción 0–1.
   ========================================================================= */
-- ¿La unidad se cuenta en enteros?
create or replace function fn_um_es_entera(p_um char(3))
returns boolean
language sql stable set search_path = public as $$
    select um_tipo in ('UNIDAD', 'EMPAQUE') from unidades_medida where id_unidad_medida = p_um;
$$;

create or replace function fn_trg_cantidad_entera()
returns trigger
language plpgsql set search_path = public as $$
declare
    v_cantidades numeric[];
    v_unidad     varchar(20);
begin
    if tg_table_name = 'insxoc' then
        v_cantidades := array[new.ixo_cantidad];
    else
        v_cantidades := array[new.ixr_cantidad, new.ixr_qty_recibida];
    end if;
    if coalesce(fn_um_es_entera(new.id_um_compra), false)
       and exists (select 1 from unnest(v_cantidades) c where c is not null and c <> trunc(c)) then
        select lower(um_descripcion) into v_unidad from unidades_medida where id_unidad_medida = new.id_um_compra;
        raise exception 'En "%" la cantidad va en números enteros (ej. 3, no 2.5).', v_unidad;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_insxoc_entera on insxoc;
create trigger trg_insxoc_entera
before insert or update of ixo_cantidad, id_um_compra on insxoc
for each row execute function fn_trg_cantidad_entera();

drop trigger if exists trg_insxrec_entera on insxrec;
create trigger trg_insxrec_entera
before insert or update of ixr_cantidad, ixr_qty_recibida, id_um_compra on insxrec
for each row execute function fn_trg_cantidad_entera();

-- Parámetros con formato fijo.
create or replace function fn_trg_parametros_validar()
returns trigger
language plpgsql set search_path = public as $$
begin
    new.par_valor := trim(new.par_valor);
    if new.par_clave = 'IVA_TARIFA' and new.par_valor !~ '^0(\.[0-9]{1,4})?$' then
        raise exception 'El IVA se escribe como proporción entre 0 y 1: 0.15 = 15 %%, 0.12 = 12 %%. Escribiste "%".', new.par_valor;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_parametros_validar on parametros;
create trigger trg_parametros_validar
before insert or update on parametros
for each row execute function fn_trg_parametros_validar();

-- Un documento aprobado, anulado o cerrado no se elimina: ni el encabezado
-- ni sus líneas (parche 15). Los argumentos: tabla del documento, columna
-- que lo identifica, columna de estado y estados en que sigue abierto.
create or replace function fn_trg_documento_cerrado()
returns trigger
language plpgsql set search_path = public as $$
declare
    v_tabla   text := tg_argv[0];
    v_clave   text := tg_argv[1];
    v_col     text := tg_argv[2];
    v_abierto text[] := tg_argv[3:];
    v_id      text := to_jsonb(old) ->> v_clave;
    v_estado  text;
begin
    if v_tabla = tg_table_name then
        v_estado := to_jsonb(old) ->> v_col;
    else
        execute format('select %I::text from %I where %I = $1', v_col, v_tabla, v_clave)
            into v_estado using v_id;
    end if;
    -- Sin documento (se está borrando en cascada junto a él) no hay nada que cuidar.
    if v_estado is not null and not trim(v_estado) = any (v_abierto) then
        raise exception 'El documento % ya está % y no se puede eliminar, ni él ni sus líneas.',
            trim(v_id),
            case trim(v_estado)
                when 'APR' then 'aprobado'   when 'ANU' then 'anulado'
                when 'CER' then 'cerrado'    when 'REC' then 'recibido'
                when 'CAN' then 'cancelado'  when 'PAG' then 'pagado'
                when 'COB' then 'cobrado'    when 'TER' then 'terminado'
                when 'CON' then 'contabilizado'
                else 'en estado ' || trim(v_estado) end
            using errcode = 'P0001';
    end if;
    return old;
end;
$$;

-- Encabezados
drop trigger if exists trg_compras_cerrado on compras;
create trigger trg_compras_cerrado before delete on compras
for each row execute function fn_trg_documento_cerrado('compras', 'id_compra', 'estado_oc', 'ABI');

drop trigger if exists trg_recepciones_cerrado on recepciones;
create trigger trg_recepciones_cerrado before delete on recepciones
for each row execute function fn_trg_documento_cerrado('recepciones', 'id_recibo', 'estado_rec', 'PEN');

drop trigger if exists trg_ajustes_cerrado on ajustes;
create trigger trg_ajustes_cerrado before delete on ajustes
for each row execute function fn_trg_documento_cerrado('ajustes', 'id_ajuste', 'estado_aju', 'ABI');

drop trigger if exists trg_producciones_cerrado on producciones;
create trigger trg_producciones_cerrado before delete on producciones
for each row execute function fn_trg_documento_cerrado('producciones', 'id_produccion', 'estado_prd', 'ABI');

drop trigger if exists trg_facturas_cerrado on facturas;
create trigger trg_facturas_cerrado before delete on facturas
for each row execute function fn_trg_documento_cerrado('facturas', 'id_factura', 'estado_fac', 'ABI');

drop trigger if exists trg_pagos_cerrado on pagos;
create trigger trg_pagos_cerrado before delete on pagos
for each row execute function fn_trg_documento_cerrado('pagos', 'id_pago', 'estado_pag', 'ABI');

drop trigger if exists trg_asientos_cerrado on asientos;
create trigger trg_asientos_cerrado before delete on asientos
for each row execute function fn_trg_documento_cerrado('asientos', 'id_asiento', 'estado_asi', 'ABI', 'PEN', 'ERR');

-- Líneas
drop trigger if exists trg_insxoc_cerrado on insxoc;
create trigger trg_insxoc_cerrado before delete on insxoc
for each row execute function fn_trg_documento_cerrado('compras', 'id_compra', 'estado_oc', 'ABI');

drop trigger if exists trg_insxrec_cerrado on insxrec;
create trigger trg_insxrec_cerrado before delete on insxrec
for each row execute function fn_trg_documento_cerrado('recepciones', 'id_recibo', 'estado_rec', 'PEN');

drop trigger if exists trg_insxaju_cerrado on insxaju;
create trigger trg_insxaju_cerrado before delete on insxaju
for each row execute function fn_trg_documento_cerrado('ajustes', 'id_ajuste', 'estado_aju', 'ABI');

drop trigger if exists trg_proxfac_cerrado on proxfac;
create trigger trg_proxfac_cerrado before delete on proxfac
for each row execute function fn_trg_documento_cerrado('facturas', 'id_factura', 'estado_fac', 'ABI');

drop trigger if exists trg_proxfacxmod_cerrado on proxfacxmod;
create trigger trg_proxfacxmod_cerrado before delete on proxfacxmod
for each row execute function fn_trg_documento_cerrado('facturas', 'id_factura', 'estado_fac', 'ABI');

drop trigger if exists trg_pagxemp_cerrado on pagxemp;
create trigger trg_pagxemp_cerrado before delete on pagxemp
for each row execute function fn_trg_documento_cerrado('pagos', 'id_pago', 'estado_pag', 'ABI');

drop trigger if exists trg_bonxempxpag_cerrado on bonxempxpag;
create trigger trg_bonxempxpag_cerrado before delete on bonxempxpag
for each row execute function fn_trg_documento_cerrado('pagos', 'id_pago', 'estado_pag', 'ABI');

drop trigger if exists trg_desxempxpag_cerrado on desxempxpag;
create trigger trg_desxempxpag_cerrado before delete on desxempxpag
for each row execute function fn_trg_documento_cerrado('pagos', 'id_pago', 'estado_pag', 'ABI');

drop trigger if exists trg_ctaxasi_cerrado on ctaxasi;
create trigger trg_ctaxasi_cerrado before delete on ctaxasi
for each row execute function fn_trg_documento_cerrado('asientos', 'id_asiento', 'estado_asi', 'ABI', 'PEN', 'ERR');

/* =========================================================================
   AUDITORÍA CRUD COMPLETA (un solo trigger genérico para todas las tablas)
   Guarda el registro anterior y el nuevo en JSONB. Los cambios de estado
   se registran como UPDATE-APROBAR, UPDATE-ANULAR, UPDATE-RECIBIR, etc.
   La API debe fijar por transacción:
     select set_config('app.id_usuario', 'USR0000001', true);
     select set_config('app.ip', '190.0.0.1', true);
   ========================================================================= */
create or replace function fn_trg_auditoria()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    v_old    jsonb;
    v_new    jsonb;
    v_accion varchar(20) := tg_op;
    v_estado text;
begin
    if tg_op in ('UPDATE', 'DELETE') then
        v_old := to_jsonb(old) - 'usr_passwordhash' - 'usr_tokenrecuperacion';
    end if;
    if tg_op in ('INSERT', 'UPDATE') then
        v_new := to_jsonb(new) - 'usr_passwordhash' - 'usr_tokenrecuperacion';
    end if;

    if tg_op = 'UPDATE' then
        if v_old = v_new then
            return null;
        end if;
        select v_new ->> k into v_estado
        from jsonb_object_keys(v_new) as k
        where k like 'estado\_%' and (v_new -> k) is distinct from (v_old -> k)
        limit 1;
        v_accion := case v_estado
            when 'APR' then 'UPDATE-APROBAR'
            when 'ANU' then 'UPDATE-ANULAR'
            when 'REC' then 'UPDATE-RECIBIR'
            when 'ENT' then 'UPDATE-ENTREGAR'
            when 'ERR' then 'UPDATE-ERROR'
            else 'UPDATE' end;
    end if;

    insert into log_auditoria (id_usuario, log_tablaafectada, log_accion, log_ip, log_valoranterior, log_valornuevo)
    values (fn_usuario_actual(), upper(tg_table_name), v_accion, nullif(current_setting('app.ip', true), ''), v_old, v_new);
    return null;
end;
$$;

do $$
declare
    v_tabla text;
begin
    foreach v_tabla in array array[
        'ciudades', 'unidades_medida', 'categorias', 'parametros',
        'departamentos', 'cargos', 'empleados', 'cargosxempleado', 'cargas',
        'pagos', 'pagxemp', 'bonificaciones', 'bonxempxpag', 'descuentos', 'desxempxpag',
        'usuarios', 'roles', 'usuariosxroles', 'permisos', 'rolesxpermisos',
        'insumos', 'conversiones_um', 'proveedores', 'insxprv', 'compras', 'insxoc', 'recepciones', 'insxrec',
        'recetas_subreceta', 'producciones', 'lotes_insumos', 'ajustes', 'insxaju',
        'productos_menu', 'recetas', 'grupos_modificadores', 'modificadores', 'productosxgrupos', 'modificadoresxinsumos',
        'clientes', 'facturas', 'proxfac', 'proxfacxmod', 'comandas', 'proxcom', 'reservas',
        'bancos', 'centros_costos', 'tipo_cuenta', 'cuentas', 'asientos', 'ctaxasi'
    ]
    loop
        execute format('drop trigger if exists trg_aud_%1$s on %1$I', v_tabla);
        execute format('create trigger trg_aud_%1$s after insert or update or delete on %1$I
                        for each row execute function fn_trg_auditoria()', v_tabla);
    end loop;
end;
$$;
