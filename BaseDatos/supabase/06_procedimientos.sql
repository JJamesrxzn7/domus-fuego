/* =========================================================================
   DOMUS FUEGO - Script 06: PROCEDIMIENTOS (como FUNCIONES de PostgreSQL)
   Se crean como FUNCTION para poder invocarlos desde la API de Supabase:
       supabase.rpc('sp_compra_aprobar', { p_id_compra: 'OC00000001' })
   o por SQL:  select sp_compra_aprobar('OC00000001');
   Cada función se ejecuta en una sola transacción: si algo falla, se
   revierte todo (ROLLBACK automático).
   El parámetro opcional p_id_usuario fija el usuario para la auditoría.
   ========================================================================= */

/* =========================================================================
   COMPRAS
   ========================================================================= */
create or replace function sp_compra_crear(
    p_id_proveedor char(10), p_fechaentrega timestamptz default null, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    if not exists (select 1 from proveedores where id_proveedor = p_id_proveedor and estado_prv = 'ACT') then
        raise exception 'El proveedor % no existe o está inactivo.', p_id_proveedor;
    end if;
    -- La entrega es un día del calendario: se toma la fecha tal como llegó (00:00 UTC = ese día).
    if p_fechaentrega is not null and (p_fechaentrega at time zone 'UTC')::date < fn_hoy() then
        raise exception 'La entrega esperada no puede ser antes de hoy.';
    end if;
    insert into compras (id_proveedor, oc_fechaentrega) values (p_id_proveedor, (p_fechaentrega at time zone 'UTC')::date)
    returning id_compra into v_id;
    return v_id;
end;
$$;

-- Agrega (o actualiza) un insumo en la OC. p_id_um_compra NULL = unidad base del insumo.
create or replace function sp_compra_agregar_insumo(
    p_id_compra char(10), p_id_insumo char(10), p_cantidad numeric, p_valor_unitario numeric,
    p_id_um_compra char(3) default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_estado    char(3);
    v_proveedor char(10);
    v_um        char(3);
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_oc, id_proveedor into v_estado, v_proveedor from compras where id_compra = p_id_compra for update;
    if v_estado is distinct from 'ABI' then
        raise exception 'Solo se agregan insumos a órdenes en estado Abierto (ABI).';
    end if;
    select coalesce(p_id_um_compra, id_um_base) into v_um
    from insumos where id_insumo = p_id_insumo and estado_ins = 'ACT';
    if v_um is null then
        raise exception 'El insumo % no existe o está inactivo.', p_id_insumo;
    end if;
    if not exists (select 1 from insxprv where id_proveedor = v_proveedor and id_insumo = p_id_insumo) then
        raise exception 'Este proveedor no ofrece ese insumo. Agrégalo en la ficha del proveedor ("Insumos que ofrece") o pídelo a otro proveedor.';
    end if;
    perform fn_factor_conversion(p_id_insumo, v_um);  -- valida que exista la conversión

    insert into insxoc (id_compra, id_insumo, id_um_compra, ixo_cantidad, ixo_valor)
    values (p_id_compra, p_id_insumo, v_um, p_cantidad, p_valor_unitario)
    on conflict (id_compra, id_insumo) do update
        set id_um_compra = excluded.id_um_compra, ixo_cantidad = excluded.ixo_cantidad, ixo_valor = excluded.ixo_valor;
end;
$$;

-- Quitar una línea solo mientras la OC está en borrador (ABI).
create or replace function sp_compra_quitar_insumo(p_id_compra char(10), p_id_insumo char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_oc from compras where id_compra = p_id_compra for update) is distinct from 'ABI' then
        raise exception 'Solo se quitan insumos de órdenes en estado Abierto (ABI).';
    end if;
    delete from insxoc where id_compra = p_id_compra and id_insumo = p_id_insumo;
end;
$$;

create or replace function sp_compra_aprobar(p_id_compra char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_oc from compras where id_compra = p_id_compra for update) is distinct from 'ABI' then
        raise exception 'La orden % no está Abierta (ABI).', p_id_compra;
    end if;
    update compras set estado_oc = 'APR' where id_compra = p_id_compra;
end;
$$;

create or replace function sp_compra_anular(p_id_compra char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_oc from compras where id_compra = p_id_compra for update) is distinct from 'ABI' then
        raise exception 'Solo se puede anular una orden en estado Abierto (ABI).';
    end if;
    update compras set estado_oc = 'ANU' where id_compra = p_id_compra;
end;
$$;

create or replace function sp_compra_ver(p_id_compra char(10))
returns setof vw_detalle_compras
language plpgsql volatile set search_path = public as $$
begin
    perform fn_registrar_log('COMPRAS', 'SELECT', null, jsonb_build_object('id_compra', p_id_compra));
    return query select * from vw_detalle_compras where id_compra = p_id_compra;
end;
$$;

/* =========================================================================
   RECEPCIONES (Bodega)
   ========================================================================= */
create or replace function sp_recepcion_registrar_linea(
    p_id_recibo char(10), p_id_insumo char(10), p_qty_recibida numeric,
    p_lote_proveedor varchar default null, p_fecha_caducidad date default null,
    p_motivo varchar default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_linea record;
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_rec from recepciones where id_recibo = p_id_recibo for update) is distinct from 'PEN' then
        raise exception 'Solo se registran cantidades en recepciones Pendientes (PEN).';
    end if;
    select ixr_cantidad into v_linea from insxrec where id_recibo = p_id_recibo and id_insumo = p_id_insumo;
    if not found then
        raise exception 'El insumo % no pertenece a la recepción %.', p_id_insumo, p_id_recibo;
    end if;
    if p_qty_recibida < 0 or p_qty_recibida > v_linea.ixr_cantidad then
        raise exception 'La cantidad recibida debe estar entre 0 y % (cantidad solicitada).', v_linea.ixr_cantidad;
    end if;
    if p_qty_recibida < v_linea.ixr_cantidad and coalesce(trim(p_motivo), '') = '' then
        raise exception 'Indique el motivo de la diferencia entre lo solicitado y lo recibido.';
    end if;
    if p_fecha_caducidad is not null and p_fecha_caducidad < fn_hoy() then
        raise exception 'No se puede recibir un lote ya caducado (%).', p_fecha_caducidad;
    end if;

    update insxrec
    set ixr_qty_recibida = p_qty_recibida, ixr_lote_proveedor = p_lote_proveedor,
        ixr_fecha_caducidad = p_fecha_caducidad, ixr_motivo = p_motivo
    where id_recibo = p_id_recibo and id_insumo = p_id_insumo;
end;
$$;

create or replace function sp_recepcion_recibir(p_id_recibo char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_rec from recepciones where id_recibo = p_id_recibo for update) is distinct from 'PEN' then
        raise exception 'Solo se confirman recepciones Pendientes (PEN).';
    end if;
    update recepciones set estado_rec = 'REC' where id_recibo = p_id_recibo;
end;
$$;

create or replace function sp_recepcion_cancelar(p_id_recibo char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_rec from recepciones where id_recibo = p_id_recibo for update) is distinct from 'PEN' then
        raise exception 'Solo se cancelan recepciones Pendientes (PEN).';
    end if;
    update recepciones set estado_rec = 'CAN' where id_recibo = p_id_recibo;
end;
$$;

/* =========================================================================
   INVENTARIO: INVENTARIO INICIAL, AJUSTES Y PRODUCCIÓN
   ========================================================================= */

-- Carga de saldo inicial (crea un lote de origen INI).
create or replace function sp_inventario_inicial(
    p_id_insumo char(10), p_cantidad numeric, p_costo_unitario numeric,
    p_fecha_caducidad date default null, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if p_cantidad <= 0 then
        raise exception 'La cantidad inicial debe ser mayor a cero.';
    end if;
    return fn_crear_lote(p_id_insumo, 'INI', p_cantidad, p_costo_unitario, p_fecha_caducidad);
end;
$$;

create or replace function sp_ajuste_crear(p_id_empleado char(10), p_descripcion varchar, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    insert into ajustes (id_empleado, aju_descripcion) values (p_id_empleado, p_descripcion)
    returning id_ajuste into v_id;
    return v_id;
end;
$$;

-- p_cantidad negativa = salida (merma, caducidad, daño, robo); positiva = sobrante por CONTEO.
create or replace function sp_ajuste_agregar_lote(
    p_id_ajuste char(10), p_id_lote char(10), p_cantidad numeric, p_tipo_motivo varchar,
    p_observacion varchar default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_lote record;
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_aju from ajustes where id_ajuste = p_id_ajuste for update) is distinct from 'ABI' then
        raise exception 'Solo se agregan lotes a ajustes en estado Abierto (ABI).';
    end if;
    select id_insumo, lot_qty_disponible, estado_lot into v_lote from lotes_insumos where id_lote = p_id_lote;
    if not found then
        raise exception 'El lote % no existe.', p_id_lote;
    end if;
    if p_cantidad < 0 and abs(p_cantidad) > v_lote.lot_qty_disponible then
        raise exception 'El lote % solo tiene % disponibles.', p_id_lote, v_lote.lot_qty_disponible;
    end if;

    insert into insxaju (id_ajuste, id_lote, id_insumo, ixa_cantidad, ixa_tipo_motivo, ixa_observacion)
    values (p_id_ajuste, p_id_lote, v_lote.id_insumo, p_cantidad, p_tipo_motivo, p_observacion)
    on conflict (id_ajuste, id_lote) do update
        set ixa_cantidad = excluded.ixa_cantidad, ixa_tipo_motivo = excluded.ixa_tipo_motivo,
            ixa_observacion = excluded.ixa_observacion;
end;
$$;

create or replace function sp_ajuste_aprobar(p_id_ajuste char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_aju from ajustes where id_ajuste = p_id_ajuste for update) is distinct from 'ABI' then
        raise exception 'El ajuste % no está en estado Abierto (ABI).', p_id_ajuste;
    end if;
    update ajustes set estado_aju = 'APR' where id_ajuste = p_id_ajuste;
end;
$$;

create or replace function sp_ajuste_anular(p_id_ajuste char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_aju from ajustes where id_ajuste = p_id_ajuste for update) is distinct from 'ABI' then
        raise exception 'Solo se pueden anular ajustes en estado Abierto (ABI).';
    end if;
    update ajustes set estado_aju = 'ANU' where id_ajuste = p_id_ajuste;
end;
$$;

create or replace function sp_ajuste_ver(p_id_ajuste char(10))
returns setof vw_ajustes_inventario
language plpgsql volatile set search_path = public as $$
begin
    perform fn_registrar_log('AJUSTES', 'SELECT', null, jsonb_build_object('id_ajuste', p_id_ajuste));
    return query select * from vw_ajustes_inventario where id_ajuste = p_id_ajuste;
end;
$$;

-- Orden interna de producción de una sub-receta (guacamole, pico de gallo, sirope...).
create or replace function sp_produccion_crear(
    p_id_insumo char(10), p_cantidad numeric, p_id_empleado char(10),
    p_fecha_caducidad date default null, p_observacion varchar default null, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    if not exists (select 1 from insumos where id_insumo = p_id_insumo and ins_es_subreceta and estado_ins = 'ACT') then
        raise exception 'El insumo % no es una sub-receta activa.', p_id_insumo;
    end if;
    insert into producciones (id_insumo, id_empleado, prd_cantidad, prd_fecha_caducidad, prd_observacion)
    values (p_id_insumo, p_id_empleado, p_cantidad, p_fecha_caducidad, p_observacion)
    returning id_produccion into v_id;
    return v_id;
end;
$$;

create or replace function sp_produccion_aprobar(p_id_produccion char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_prd from producciones where id_produccion = p_id_produccion for update) is distinct from 'ABI' then
        raise exception 'La producción % no está en estado Abierto (ABI).', p_id_produccion;
    end if;
    update producciones set estado_prd = 'APR' where id_produccion = p_id_produccion;
end;
$$;

create or replace function sp_produccion_anular(p_id_produccion char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_prd from producciones where id_produccion = p_id_produccion for update) is distinct from 'ABI' then
        raise exception 'Solo se anulan producciones en estado Abierto (ABI).';
    end if;
    update producciones set estado_prd = 'ANU' where id_produccion = p_id_produccion;
end;
$$;

/* =========================================================================
   VENTAS (FACTURAS)
   ========================================================================= */
create or replace function sp_factura_crear(
    p_id_empleado char(10), p_id_cliente char(10) default null, p_formapago varchar default 'EFECTIVO',
    p_descripcion varchar default null, p_descuento numeric default 0, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    insert into facturas (id_cliente, id_empleado, fac_descripcion, fac_formapago, fac_descuento)
    values (coalesce(p_id_cliente, fn_parametro('CLIENTE_CONSUMIDOR_FINAL')), p_id_empleado, p_descripcion,
            upper(p_formapago), 0)
    returning id_factura into v_id;
    if coalesce(p_descuento, 0) > 0 then
        perform sp_factura_descuento(v_id, p_descuento);
    end if;
    return v_id;
end;
$$;

-- Agrega un plato con sus modificadores. Devuelve el número de línea.
-- Ej: select sp_factura_agregar_producto('FAC0000001', 'PRO0000013', 2, array['MOD0000001','MOD0000008'], 'Sin sal');
create or replace function sp_factura_agregar_producto(
    p_id_factura char(10), p_id_producto char(10), p_cantidad int,
    p_modificadores char(10)[] default '{}', p_observacion varchar default null, p_id_usuario char(10) default null)
returns smallint
language plpgsql volatile set search_path = public as $$
declare
    v_precio  numeric;
    v_extra   numeric;
    v_linea   smallint;
    v_grupo   record;
    v_mods    char(10)[] := coalesce(p_modificadores, '{}');
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_fac from facturas where id_factura = p_id_factura for update) is distinct from 'ABI' then
        raise exception 'Solo se agregan productos a facturas en estado Abierto (ABI).';
    end if;
    select pro_precio_venta into v_precio from productos_menu where id_producto = p_id_producto and estado_prod = 'ACT';
    if v_precio is null then
        raise exception 'El producto % no existe o está inactivo.', p_id_producto;
    end if;

    -- Los modificadores deben pertenecer a grupos que ofrece el producto
    if exists (
        select 1 from unnest(v_mods) as x(id_mod)
        where not exists (
            select 1 from modificadores m
            join productosxgrupos pg on pg.id_grupo = m.id_grupo and pg.id_producto = p_id_producto
            where m.id_modificador = x.id_mod and m.estado_mod = 'ACT')) then
        raise exception 'Hay modificadores que no aplican al producto %.', p_id_producto;
    end if;

    -- Respetar mínimos y máximos de cada grupo (ej. "Papas a elección": exactamente 1)
    for v_grupo in
        select g.gmo_nombre, g.gmo_min_seleccion, g.gmo_max_seleccion,
               (select count(distinct x.id_mod) from unnest(v_mods) as x(id_mod)
                join modificadores m on m.id_modificador = x.id_mod
                where m.id_grupo = g.id_grupo) as elegidos
        from productosxgrupos pg
        join grupos_modificadores g on g.id_grupo = pg.id_grupo and g.estado_gmo = 'ACT'
        where pg.id_producto = p_id_producto
    loop
        if v_grupo.elegidos < v_grupo.gmo_min_seleccion or v_grupo.elegidos > v_grupo.gmo_max_seleccion then
            raise exception '"%": elija entre % y % opción(es).',
                v_grupo.gmo_nombre, v_grupo.gmo_min_seleccion, v_grupo.gmo_max_seleccion;
        end if;
    end loop;

    select coalesce(sum(m.mod_precio_extra), 0) into v_extra
    from modificadores m where m.id_modificador = any (v_mods);

    select coalesce(max(pxf_linea), 0) + 1 into v_linea from proxfac where id_factura = p_id_factura;

    insert into proxfac (id_factura, pxf_linea, id_producto, pxf_cantidad, pxf_precio, pxf_observacion)
    values (p_id_factura, v_linea, p_id_producto, p_cantidad, v_precio + v_extra, p_observacion);

    insert into proxfacxmod (id_factura, pxf_linea, id_modificador, pfm_precio_extra)
    select p_id_factura, v_linea, m.id_modificador, m.mod_precio_extra
    from modificadores m where m.id_modificador = any (v_mods);

    return v_linea;
end;
$$;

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

-- Fija el descuento en valor (USD). Si p_es_porcentaje, se interpreta como % del subtotal.
create or replace function sp_factura_descuento(
    p_id_factura char(10), p_descuento numeric, p_es_porcentaje boolean default false, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_factura record;
    v_valor   numeric;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_fac, fac_subtotal into v_factura from facturas where id_factura = p_id_factura for update;
    if v_factura.estado_fac is distinct from 'ABI' then
        raise exception 'Solo se aplican descuentos a facturas en estado Abierto (ABI).';
    end if;
    if coalesce(v_factura.fac_subtotal, 0) <= 0 then
        raise exception 'Agrega productos antes de aplicar un descuento.';
    end if;
    v_valor := round(case when p_es_porcentaje then v_factura.fac_subtotal * p_descuento / 100 else p_descuento end, 2);
    if v_valor < 0 then
        raise exception 'El descuento no puede ser negativo.';
    end if;
    -- Una factura no se cobra en $0: el descuento debe dejar algo por cobrar.
    if v_valor >= v_factura.fac_subtotal then
        raise exception 'El descuento no puede cubrir todo el subtotal: la factura quedaría en $0.';
    end if;
    update facturas set fac_descuento = v_valor where id_factura = p_id_factura;
end;
$$;

-- Enviar a cocina/barra: solo las líneas aún no enviadas (ABI). Descuenta inventario (FEFO),
-- fija su costo y crea una comanda nueva por área (cada ronda es una comanda).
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

-- Cobrar: cliente (vacío = consumidor final), forma de pago y fecha del cobro; luego aprueba.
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

create or replace function sp_factura_aprobar(p_id_factura char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_factura record;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_fac, fac_total into v_factura from facturas where id_factura = p_id_factura for update;
    if v_factura.estado_fac is distinct from 'ABI' then
        raise exception 'Solo se aprueban facturas en estado Abierto (ABI).';
    end if;
    -- Sin productos lo rechaza el trigger; con productos, el total debe ser mayor a $0.
    if exists (select 1 from proxfac where id_factura = p_id_factura and estado_pxf <> 'ANU')
       and coalesce(v_factura.fac_total, 0) <= 0 then
        raise exception 'El total de la factura es $0: no se puede cobrar.';
    end if;
    update facturas set estado_fac = 'APR' where id_factura = p_id_factura;
end;
$$;

create or replace function sp_factura_anular(p_id_factura char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_fac from facturas where id_factura = p_id_factura for update) is distinct from 'ABI' then
        raise exception 'Factura ya aprobada o anulada: no se puede anular.';
    end if;
    update facturas set estado_fac = 'ANU' where id_factura = p_id_factura;
end;
$$;

create or replace function sp_factura_ver(p_id_factura char(10))
returns setof vw_detalle_ventas
language plpgsql volatile set search_path = public as $$
begin
    perform fn_registrar_log('FACTURAS', 'SELECT', null, jsonb_build_object('id_factura', p_id_factura));
    return query select * from vw_detalle_ventas where id_factura = p_id_factura;
end;
$$;

/* =========================================================================
   COMANDAS (Cocina / Barra)
   ========================================================================= */
create or replace function sp_comanda_cambiar_estado(p_id_comanda char(10), p_estado char(3), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    perform 1 from comandas where id_comanda = p_id_comanda for update;
    if not found then
        raise exception 'La comanda % no existe.', p_id_comanda;
    end if;
    update comandas set estado_com = upper(p_estado) where id_comanda = p_id_comanda;
end;
$$;

/* =========================================================================
   RESERVAS
   sp_reserva_crear es pública (SECURITY DEFINER): la web puede llamarla
   con la clave anon sin tener acceso directo a la tabla.
   ========================================================================= */
/* -------------------------------------------------------------------------
   Normaliza y valida un teléfono. Devuelve el número limpio o lanza error.
   Acepta: celular 09XXXXXXXX, fijo 0[2-7]XXXXXXX, +593..., o internacional +XXXXXXXX.
   Rechaza números ficticios: todos iguales, secuencias, pocos dígitos distintos.
   ------------------------------------------------------------------------- */
create or replace function fn_telefono_validar(p_telefono varchar)
returns varchar
language plpgsql
immutable
set search_path = public
as $$
declare
    v_tel varchar;
    v_abonado varchar;
begin
    if p_telefono is null or length(p_telefono) > 20 then
        raise exception 'El teléfono no es válido.' using errcode = 'P0001';
    end if;
    v_tel := regexp_replace(p_telefono, '[\s().-]', '', 'g');
    if v_tel !~ '^\+?\d+$' then
        raise exception 'El teléfono solo puede tener números.' using errcode = 'P0001';
    end if;
    if v_tel like '+593%' then
        v_tel := '0' || substr(v_tel, 5);
    elsif v_tel like '593%' and length(v_tel) in (11, 12) then
        v_tel := '0' || substr(v_tel, 4);
    end if;

    if v_tel ~ '^09\d{8}$' then
        v_abonado := substr(v_tel, 3);        -- 8 dígitos después de 09
    elsif v_tel ~ '^0[2-7]\d{7}$' then
        v_abonado := substr(v_tel, 3);        -- 7 dígitos después del código de provincia
    elsif v_tel ~ '^\+[1-9]\d{7,13}$' then
        v_abonado := substr(v_tel, length(v_tel) - 7);
    else
        raise exception 'Escribe un celular de 10 dígitos (09XXXXXXXX) o un teléfono fijo con su código (02XXXXXXX).'
            using errcode = 'P0001';
    end if;

    if v_abonado ~ '^(\d)\1+$'
       or '0123456789012' like '%' || v_abonado || '%'
       or '9876543210987' like '%' || v_abonado || '%'
       or (select count(distinct d) from unnest(string_to_array(v_abonado, null)) d) < 3 then
        raise exception 'Ese número de teléfono no parece real. Escribe un número donde podamos contactarte.'
            using errcode = 'P0001';
    end if;
    return v_tel;
end;
$$;

/* -------------------------------------------------------------------------
   Crear reserva (web pública con la clave anon, o el sistema administrativo).
   Todas las reglas se validan AQUÍ aunque la web también las valide:
   cualquiera puede llamar a esta función directamente.
   ------------------------------------------------------------------------- */
create or replace function sp_reserva_crear(
    p_nombre_contacto varchar, p_telefono varchar, p_fecha date, p_hora time, p_num_personas int,
    p_mail varchar default null, p_ocasion varchar default null, p_observaciones varchar default null,
    p_origen char(3) default 'WEB', p_id_cliente char(10) default null)
returns char(10)
language plpgsql volatile security definer set search_path = public as $$
declare
    v_id          char(10);
    v_rol         text;
    v_publico     boolean;
    v_nombre      varchar;
    v_telefono    varchar;
    v_mail        varchar;
    v_obs         varchar;
    v_ocasion     varchar;
    v_origen      char(3);
    v_ahora       timestamp;
    v_inicio      time    := coalesce(fn_parametro_opcional('RESERVA_HORA_INICIO'), '12:00')::time;
    v_fin         time    := coalesce(fn_parametro_opcional('RESERVA_HORA_FIN'), '22:00')::time;
    v_anticipa    int     := coalesce(fn_parametro_opcional('RESERVA_MINUTOS_ANTICIPACION'), '30')::int;
    v_dias_max    int     := coalesce(fn_parametro_opcional('RESERVA_DIAS_MAX'), '60')::int;
    v_max_pers    int     := coalesce(fn_parametro_opcional('RESERVA_MAX_PERSONAS_WEB'), '20')::int;
    v_max_activas int     := coalesce(fn_parametro_opcional('RESERVA_MAX_ACTIVAS_TELEFONO'), '3')::int;
begin
    -- ¿Quién llama? La clave pública (anon/authenticated) tiene reglas más estrictas.
    begin
        v_rol := nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role';
    exception when others then
        v_rol := null;
    end;
    v_publico := coalesce(v_rol, '') in ('anon', 'authenticated');
    v_origen  := case when v_publico then 'WEB' else upper(coalesce(p_origen, 'WEB')) end;

    -- 1. Longitudes ANTES de procesar nada (evita cargas gigantes).
    if length(p_nombre_contacto) > 60 or length(p_telefono) > 20 or length(p_mail) > 60
       or length(p_ocasion) > 40 or length(p_observaciones) > 250 then
        raise exception 'Uno de los datos es demasiado largo.' using errcode = 'P0001';
    end if;

    -- 2. Nombre: solo letras, espacios, apóstrofo, punto o guion; al menos 2 letras.
    v_nombre := regexp_replace(trim(coalesce(p_nombre_contacto, '')), '\s+', ' ', 'g');
    if v_nombre = '' then
        raise exception 'El nombre es obligatorio.' using errcode = 'P0001';
    end if;
    if v_nombre !~ '^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ'' .-]+$'
       or length(regexp_replace(v_nombre, '[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ]', '', 'g')) < 2
       or v_nombre ~* '([a-záéíóúñ])\1{3,}' then
        raise exception 'Escribe un nombre válido (solo letras).' using errcode = 'P0001';
    end if;

    -- 3. Teléfono real.
    v_telefono := fn_telefono_validar(p_telefono);

    -- 4. Correo (opcional).
    v_mail := nullif(lower(trim(p_mail)), '');
    if v_mail is not null and v_mail !~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$' then
        raise exception 'El correo electrónico no es válido.' using errcode = 'P0001';
    end if;

    -- 5. Personas.
    if not v_publico then
        v_max_pers := 50;  -- el personal puede registrar grupos grandes
    end if;
    if p_num_personas is null or p_num_personas < 1 or p_num_personas > v_max_pers then
        raise exception 'El número de personas debe estar entre 1 y %.', v_max_pers using errcode = 'P0001';
    end if;

    -- 6. Fecha y hora: nada en el pasado, con anticipación mínima, dentro del horario y del rango.
    if p_fecha is null or p_hora is null then
        raise exception 'La fecha y la hora son obligatorias.' using errcode = 'P0001';
    end if;
    v_ahora := now() at time zone coalesce(fn_parametro_opcional('ZONA_HORARIA'), 'America/Guayaquil');
    if p_fecha + p_hora < v_ahora then
        raise exception 'La fecha y hora elegidas ya pasaron. Elige un horario futuro.' using errcode = 'P0001';
    end if;
    if v_publico and p_fecha + p_hora < v_ahora + make_interval(mins => v_anticipa) then
        raise exception 'Las reservas en línea deben hacerse con al menos % minutos de anticipación.', v_anticipa
            using errcode = 'P0001';
    end if;
    if p_fecha > v_ahora::date + v_dias_max then
        raise exception 'Solo aceptamos reservas hasta % días adelante.', v_dias_max using errcode = 'P0001';
    end if;
    if p_hora < v_inicio or p_hora > v_fin or extract(minute from p_hora)::int % 15 <> 0
       or extract(second from p_hora) <> 0 then
        raise exception 'Elige una hora entre las % y las % (cada 15 o 30 minutos).',
            to_char(v_inicio, 'HH24:MI'), to_char(v_fin, 'HH24:MI') using errcode = 'P0001';
    end if;

    -- 7. Ocasión y observaciones: texto plano, sin etiquetas ni caracteres de control.
    v_ocasion := nullif(trim(p_ocasion), '');
    if v_publico and v_ocasion is not null
       and v_ocasion not in ('Cumpleaños', 'Aniversario', 'Negocios', 'Cita') then
        raise exception 'La ocasión elegida no es válida.' using errcode = 'P0001';
    end if;
    v_obs := nullif(trim(regexp_replace(coalesce(p_observaciones, ''), '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '', 'g')), '');
    if v_obs ~ '[<>{}]' or v_obs ~* '(https?://|www\.)' then
        raise exception 'La nota no puede contener enlaces ni símbolos como < > { }.' using errcode = 'P0001';
    end if;

    -- 8. Antiabuso: duplicados, demasiadas reservas por teléfono y ráfagas desde la web.
    if exists (select 1 from reservas
               where res_telefono = v_telefono and res_fecha = p_fecha and estado_res in ('PEN', 'CNF')) then
        raise exception 'Ya tienes una reserva para ese día. Si necesitas cambiarla, contáctanos con tu código.'
            using errcode = 'P0001';
    end if;
    if (select count(*) from reservas
        where res_telefono = v_telefono and estado_res in ('PEN', 'CNF') and res_fecha >= v_ahora::date) >= v_max_activas then
        raise exception 'Este teléfono ya tiene % reservas pendientes. Espera la confirmación o contáctanos.', v_max_activas
            using errcode = 'P0001';
    end if;
    if v_publico and (select count(*) from reservas
                      where res_origen = 'WEB' and res_fecha_registro > now() - interval '1 minute') >= 20 then
        raise exception 'Estamos recibiendo muchas solicitudes. Inténtalo de nuevo en un minuto.' using errcode = 'P0001';
    end if;

    insert into reservas (id_cliente, res_nombre_contacto, res_telefono, res_mail, res_fecha, res_hora,
                          res_num_personas, res_ocasion, res_observaciones, res_origen)
    values (case when v_publico then null else p_id_cliente end, v_nombre, v_telefono, v_mail, p_fecha, p_hora,
            p_num_personas, v_ocasion, v_obs, v_origen)
    returning id_reserva into v_id;
    return v_id;
end;
$$;

create or replace function sp_reserva_confirmar(p_id_reserva char(10), p_id_empleado char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    update reservas set estado_res = 'CNF', id_empleado = p_id_empleado where id_reserva = p_id_reserva;
    if not found then
        raise exception 'La reserva % no existe.', p_id_reserva;
    end if;
end;
$$;

create or replace function sp_reserva_cancelar(p_id_reserva char(10), p_motivo varchar default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    update reservas set estado_res = 'CAN', res_motivo_cancelacion = p_motivo where id_reserva = p_id_reserva;
    if not found then
        raise exception 'La reserva % no existe.', p_id_reserva;
    end if;
end;
$$;

create or replace function sp_reserva_registrar_asistencia(p_id_reserva char(10), p_asistio boolean, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    update reservas set estado_res = case when p_asistio then 'ASI' else 'NAS' end where id_reserva = p_id_reserva;
    if not found then
        raise exception 'La reserva % no existe.', p_id_reserva;
    end if;
end;
$$;

/* =========================================================================
   MENÚ PÚBLICO (para la página web, clave anon)
   Devuelve las categorías con sus platos visibles y modificadores en JSON.
   No expone costos ni recetas.
   ========================================================================= */
create or replace function fn_menu_publico()
returns jsonb
language sql stable security definer set search_path = public as $$
    select coalesce(jsonb_agg(cat order by orden), '[]'::jsonb)
    from (
        select c.cat_orden as orden,
               jsonb_build_object(
                   'id_categoria', c.id_categoria,
                   'categoria', c.cat_nombre,
                   'descripcion', c.cat_descripcion,
                   'productos', coalesce((
                       select jsonb_agg(jsonb_build_object(
                                  'id_producto', p.id_producto,
                                  'nombre', p.pro_descripcion,
                                  'detalle', p.pro_detalle,
                                  'porcion', p.pro_porcion,
                                  'precio', p.pro_precio_venta,
                                  'imagen_url', p.pro_imagen_url,
                                  'opciones', (
                                      select jsonb_agg(jsonb_build_object(
                                                 'grupo', g.gmo_nombre,
                                                 'minimo', g.gmo_min_seleccion,
                                                 'maximo', g.gmo_max_seleccion,
                                                 'modificadores', (
                                                     select jsonb_agg(jsonb_build_object(
                                                                'id_modificador', m.id_modificador,
                                                                'nombre', m.mod_nombre,
                                                                'precio_extra', m.mod_precio_extra)
                                                            order by m.mod_orden, m.mod_nombre)
                                                     from modificadores m
                                                     where m.id_grupo = g.id_grupo and m.estado_mod = 'ACT'))
                                             order by pg.pxg_orden)
                                      from productosxgrupos pg
                                      join grupos_modificadores g on g.id_grupo = pg.id_grupo and g.estado_gmo = 'ACT'
                                      where pg.id_producto = p.id_producto))
                              order by p.pro_orden, p.pro_descripcion)
                       from productos_menu p
                       where p.id_categoria = c.id_categoria and p.estado_prod = 'ACT' and p.pro_visible_web), '[]'::jsonb)
               ) as cat
        from categorias c
        where c.cat_tipo = 'MEN' and c.estado_cat = 'ACT'
          and exists (select 1 from productos_menu p
                      where p.id_categoria = c.id_categoria and p.estado_prod = 'ACT' and p.pro_visible_web)
    ) t;
$$;

/* =========================================================================
   TALENTO HUMANO (ROL DE PAGOS)
   ========================================================================= */
create or replace function sp_pago_crear(
    p_descripcion varchar, p_fecha_inicio date, p_fecha_fin date, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    insert into pagos (pag_descripcion, pag_fecha_inicio, pag_fecha_fin)
    values (p_descripcion, p_fecha_inicio, p_fecha_fin)
    returning id_pago into v_id;
    return v_id;
end;
$$;

-- Incluye a todos los empleados activos con su sueldo y el aporte personal al IESS (9.45%).
create or replace function sp_pago_generar_nomina(p_id_pago char(10), p_id_usuario char(10) default null)
returns int
language plpgsql volatile set search_path = public as $$
declare
    v_pago      record;
    v_desc_iess char(10) := fn_parametro('DESCUENTO_IESS');
    v_incluidos int;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_pag, pag_fecha_fin into v_pago from pagos where id_pago = p_id_pago for update;
    if v_pago.estado_pag is distinct from 'ABI' then
        raise exception 'El rol de pagos % no está Abierto (ABI).', p_id_pago;
    end if;

    insert into pagxemp (id_pago, id_empleado, pxe_sueldo)
    select p_id_pago, e.id_empleado, e.emp_sueldo
    from empleados e
    where e.estado_emp = 'ACT'
      and not exists (select 1 from pagxemp x where x.id_pago = p_id_pago and x.id_empleado = e.id_empleado);
    get diagnostics v_incluidos = row_count;

    insert into desxempxpag (id_pago, id_empleado, id_descuento, dxe_fecha, dxe_valor)
    select x.id_pago, x.id_empleado, v_desc_iess, v_pago.pag_fecha_fin, fn_calcular_iess(x.pxe_sueldo)
    from pagxemp x
    where x.id_pago = p_id_pago and x.pxe_sueldo > 0
      and not exists (select 1 from desxempxpag d
                      where d.id_pago = x.id_pago and d.id_empleado = x.id_empleado and d.id_descuento = v_desc_iess);
    return v_incluidos;
end;
$$;

create or replace function sp_pago_agregar_bonificacion(
    p_id_pago char(10), p_id_empleado char(10), p_id_bonificacion char(10), p_valor numeric default null,
    p_fecha date default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_pag from pagos where id_pago = p_id_pago for update) is distinct from 'ABI' then
        raise exception 'El rol de pagos % no está Abierto (ABI).', p_id_pago;
    end if;
    insert into bonxempxpag (id_pago, id_empleado, id_bonificacion, bxe_fecha, bxe_valor)
    select p_id_pago, p_id_empleado, b.id_bonificacion, coalesce(p_fecha, fn_hoy()), coalesce(p_valor, b.bon_valor)
    from bonificaciones b where b.id_bonificacion = p_id_bonificacion;
end;
$$;

create or replace function sp_pago_agregar_descuento(
    p_id_pago char(10), p_id_empleado char(10), p_id_descuento char(10), p_valor numeric default null,
    p_fecha date default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_pag from pagos where id_pago = p_id_pago for update) is distinct from 'ABI' then
        raise exception 'El rol de pagos % no está Abierto (ABI).', p_id_pago;
    end if;
    insert into desxempxpag (id_pago, id_empleado, id_descuento, dxe_fecha, dxe_valor)
    select p_id_pago, p_id_empleado, d.id_descuento, coalesce(p_fecha, fn_hoy()), coalesce(p_valor, d.des_valor)
    from descuentos d where d.id_descuento = p_id_descuento;
end;
$$;

create or replace function sp_pago_aprobar(p_id_pago char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_pag from pagos where id_pago = p_id_pago for update) is distinct from 'ABI' then
        raise exception 'El rol de pagos no está en estado Abierto (ABI).';
    end if;
    update pagos set estado_pag = 'APR' where id_pago = p_id_pago;
end;
$$;

create or replace function sp_pago_anular(p_id_pago char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_pag from pagos where id_pago = p_id_pago for update) is distinct from 'ABI' then
        raise exception 'Solo se pueden anular roles de pago en estado Abierto (ABI).';
    end if;
    update pagos set estado_pag = 'ANU' where id_pago = p_id_pago;
end;
$$;

create or replace function sp_pago_ver(p_id_pago char(10))
returns setof vw_pagos_empleados
language plpgsql volatile set search_path = public as $$
begin
    perform fn_registrar_log('PAGOS', 'SELECT', null, jsonb_build_object('id_pago', p_id_pago));
    return query select * from vw_pagos_empleados where id_pago = p_id_pago;
end;
$$;

/* =========================================================================
   CONTABILIDAD
   ========================================================================= */
create or replace function sp_asiento_crear(p_descripcion varchar, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    insert into asientos (asi_descripcion, asi_origen, estado_asi) values (p_descripcion, 'MAN', 'ABI')
    returning id_asiento into v_id;
    return v_id;
end;
$$;

create or replace function sp_asiento_agregar_linea(
    p_id_asiento char(10), p_id_cuenta varchar, p_debe numeric, p_haber numeric,
    p_id_centrocosto char(10) default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_asi from asientos where id_asiento = p_id_asiento for update) not in ('ABI', 'PEN') then
        raise exception 'Solo se agregan cuentas a asientos Abiertos o Pendientes. Si está en Error, reábralo.';
    end if;
    if coalesce(p_debe, 0) > 0 and coalesce(p_haber, 0) > 0 then
        raise exception 'Una línea va al DEBE o al HABER, no a ambos.';
    end if;
    perform fn_asiento_linea(p_id_asiento, p_id_cuenta, p_debe, p_haber, p_id_centrocosto);
end;
$$;

-- Aprueba si DEBE = HABER; si no cuadra, el asiento queda en ERR (y se informa, sin perder el cambio).
create or replace function sp_asiento_aprobar(p_id_asiento char(10), p_id_usuario char(10) default null)
returns text
language plpgsql volatile set search_path = public as $$
declare
    v_asiento record;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_asi, asi_total_debe, asi_total_haber into v_asiento
    from asientos where id_asiento = p_id_asiento for update;

    if v_asiento.estado_asi not in ('ABI', 'PEN', 'ERR') then
        raise exception 'Solo se aprueban asientos Abiertos, Pendientes o con Error.';
    end if;

    if v_asiento.asi_total_debe = v_asiento.asi_total_haber and v_asiento.asi_total_debe > 0 then
        update asientos set estado_asi = 'APR' where id_asiento = p_id_asiento;
        return 'APR: asiento aprobado y mayorizado.';
    end if;

    if v_asiento.estado_asi <> 'ERR' then
        update asientos set estado_asi = 'ERR' where id_asiento = p_id_asiento;
    end if;
    return format('ERR: el asiento no cuadra (Debe %s / Haber %s).', v_asiento.asi_total_debe, v_asiento.asi_total_haber);
end;
$$;

create or replace function sp_asiento_reabrir(p_id_asiento char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_asi from asientos where id_asiento = p_id_asiento for update) is distinct from 'ERR' then
        raise exception 'Solo se reabren asientos en estado Error (ERR).';
    end if;
    update asientos set estado_asi = 'ABI' where id_asiento = p_id_asiento;
end;
$$;

create or replace function sp_asiento_anular(p_id_asiento char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if (select estado_asi from asientos where id_asiento = p_id_asiento for update) not in ('ABI', 'PEN', 'ERR') then
        raise exception 'El asiento ya fue aprobado o anulado previamente.';
    end if;
    update asientos set estado_asi = 'ANU' where id_asiento = p_id_asiento;
end;
$$;

create or replace function sp_asiento_ver(p_id_asiento char(10))
returns setof vw_detalle_asientos
language plpgsql volatile set search_path = public as $$
begin
    perform fn_registrar_log('ASIENTOS', 'SELECT', null, jsonb_build_object('id_asiento', p_id_asiento));
    return query select * from vw_detalle_asientos where id_asiento = p_id_asiento;
end;
$$;

/* =========================================================================
   SEGURIDAD: LOGIN DEL SISTEMA ADMINISTRATIVO
   -------------------------------------------------------------------------
   Usa las tablas USUARIOS, ROLES, USUARIOSXROLES, PERMISOS, ROLESXPERMISOS.
   - Las claves se guardan con bcrypt (pgcrypto): nunca en texto plano.
   - 5 intentos fallidos seguidos bloquean al usuario (estado BLO).
   - El rol ADMINISTRADOR tiene acceso a TODO, aunque falte un permiso.
   - Estas funciones las llama la API con la service_role key; la clave
     pública (anon / authenticated) no puede ejecutarlas.
   ========================================================================= */

-- Establece (o restablece) la clave de un usuario y lo desbloquea.
create or replace function sp_usuario_establecer_clave(
    p_username varchar, p_clave varchar, p_requiere_cambio boolean default false, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public, extensions as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if p_clave is null or length(p_clave) < 8 then
        raise exception 'La clave debe tener al menos 8 caracteres.';
    end if;
    update usuarios
       set usr_passwordhash        = extensions.crypt(p_clave, extensions.gen_salt('bf', 10)),
           usr_intentosfallidos    = 0,
           usr_requierecambioclave = coalesce(p_requiere_cambio, false),
           usr_fechacambioclave    = now(),
           usr_tokenrecuperacion   = null,
           estado_usr              = case when estado_usr = 'BLO' then 'ACT' else estado_usr end
     where usr_username = lower(trim(p_username));
    if not found then
        raise exception 'El usuario % no existe.', p_username;
    end if;
end;
$$;

-- Crea un usuario para un empleado y le asigna roles por nombre.
create or replace function sp_usuario_crear(
    p_id_empleado char(10), p_username varchar, p_clave varchar,
    p_roles varchar[] default array[]::varchar[], p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public, extensions as $$
declare
    v_id char(10);
    v_rol varchar;
begin
    perform fn_set_usuario(p_id_usuario);
    if p_username is null or length(trim(p_username)) < 3 then
        raise exception 'El nombre de usuario debe tener al menos 3 caracteres.';
    end if;
    if not exists (select 1 from empleados where id_empleado = p_id_empleado) then
        raise exception 'El empleado % no existe.', p_id_empleado;
    end if;
    insert into usuarios (id_empleado, usr_username)
    values (p_id_empleado, lower(trim(p_username)))
    returning id_usuario into v_id;

    perform sp_usuario_establecer_clave(p_username, p_clave, true, p_id_usuario);

    foreach v_rol in array coalesce(p_roles, array[]::varchar[]) loop
        insert into usuariosxroles (id_usuario, id_rol)
        select v_id, r.id_rol from roles r where r.rol_nombre = upper(trim(v_rol)) and r.estado_rol = 'ACT';
        if not found then
            raise exception 'El rol % no existe o está inactivo.', v_rol;
        end if;
    end loop;
    return v_id;
end;
$$;

-- ¿El usuario tiene el permiso módulo/acción? El ADMINISTRADOR siempre sí.
create or replace function fn_usuario_tiene_permiso(p_id_usuario char(10), p_modulo varchar, p_accion varchar)
returns boolean
language sql stable set search_path = public as $$
    select exists (
        select 1
        from usuarios u
        join usuariosxroles uxr on uxr.id_usuario = u.id_usuario and uxr.estado_uxr = 'ACT'
        join roles r on r.id_rol = uxr.id_rol and r.estado_rol = 'ACT'
        left join rolesxpermisos rxp on rxp.id_rol = r.id_rol and rxp.estado_rxp = 'ACT'
        left join permisos p on p.id_permiso = rxp.id_permiso and p.estado_prm = 'ACT'
        where u.id_usuario = p_id_usuario
          and u.estado_usr = 'ACT'
          and (r.rol_nombre = 'ADMINISTRADOR'
               or (p.prm_modulo = upper(p_modulo) and p.prm_accion = upper(p_accion)))
    );
$$;

-- Perfil completo del usuario (roles y permisos) para la sesión del frontend.
create or replace function fn_usuario_perfil(p_id_usuario char(10))
returns jsonb
language sql stable set search_path = public as $$
    select jsonb_build_object(
        'id_usuario', u.id_usuario,
        'username', u.usr_username,
        'id_empleado', e.id_empleado,
        'nombre', trim(e.emp_nombre1 || ' ' || e.emp_apellido1),
        'requiere_cambio_clave', u.usr_requierecambioclave,
        'es_admin', exists (
            select 1 from usuariosxroles x join roles r on r.id_rol = x.id_rol
            where x.id_usuario = u.id_usuario and x.estado_uxr = 'ACT'
              and r.estado_rol = 'ACT' and r.rol_nombre = 'ADMINISTRADOR'),
        'roles', coalesce((
            select jsonb_agg(r.rol_nombre order by r.rol_nombre)
            from usuariosxroles x join roles r on r.id_rol = x.id_rol
            where x.id_usuario = u.id_usuario and x.estado_uxr = 'ACT' and r.estado_rol = 'ACT'), '[]'::jsonb),
        'permisos', coalesce((
            select jsonb_agg(distinct jsonb_build_object('modulo', p.prm_modulo, 'accion', p.prm_accion))
            from usuariosxroles x
            join roles r on r.id_rol = x.id_rol and r.estado_rol = 'ACT'
            join rolesxpermisos rxp on rxp.id_rol = r.id_rol and rxp.estado_rxp = 'ACT'
            join permisos p on p.id_permiso = rxp.id_permiso and p.estado_prm = 'ACT'
            where x.id_usuario = u.id_usuario and x.estado_uxr = 'ACT'), '[]'::jsonb)
    )
    from usuarios u
    join empleados e on e.id_empleado = u.id_empleado
    where u.id_usuario = p_id_usuario;
$$;

-- Login. No lanza excepción si falla (así el conteo de intentos se guarda):
-- devuelve {"ok": false, "mensaje": ...} o {"ok": true, ...perfil}.
create or replace function sp_login(p_username varchar, p_clave varchar, p_ip varchar default null)
returns jsonb
language plpgsql volatile set search_path = public, extensions as $$
declare
    v_usr usuarios%rowtype;
    v_max int := 5;
    v_msg_error constant varchar := 'Usuario o clave incorrectos.';
begin
    if p_ip is not null then
        perform set_config('app.ip', p_ip, true);
    end if;

    select * into v_usr from usuarios where usr_username = lower(trim(p_username)) for update;

    if not found then
        perform fn_registrar_log('USUARIOS', 'LOGIN_FAIL', null, jsonb_build_object('username', p_username));
        return jsonb_build_object('ok', false, 'mensaje', v_msg_error);
    end if;

    perform set_config('app.id_usuario', v_usr.id_usuario, true);

    if v_usr.estado_usr = 'BLO' then
        perform fn_registrar_log('USUARIOS', 'LOGIN_FAIL', null, jsonb_build_object('motivo', 'BLOQUEADO'));
        return jsonb_build_object('ok', false, 'mensaje', 'Usuario bloqueado por intentos fallidos. Contacte al administrador.');
    end if;
    if v_usr.estado_usr = 'INA' then
        perform fn_registrar_log('USUARIOS', 'LOGIN_FAIL', null, jsonb_build_object('motivo', 'INACTIVO'));
        return jsonb_build_object('ok', false, 'mensaje', 'Usuario inactivo.');
    end if;
    if v_usr.usr_passwordhash is null then
        perform fn_registrar_log('USUARIOS', 'LOGIN_FAIL', null, jsonb_build_object('motivo', 'SIN_CLAVE'));
        return jsonb_build_object('ok', false, 'mensaje', 'El usuario aún no tiene clave asignada.');
    end if;

    if extensions.crypt(coalesce(p_clave, ''), v_usr.usr_passwordhash) <> v_usr.usr_passwordhash then
        update usuarios
           set usr_intentosfallidos = usr_intentosfallidos + 1,
               estado_usr = case when usr_intentosfallidos + 1 >= v_max then 'BLO' else estado_usr end
         where id_usuario = v_usr.id_usuario;
        perform fn_registrar_log('USUARIOS', 'LOGIN_FAIL', null,
            jsonb_build_object('intentos', v_usr.usr_intentosfallidos + 1));
        if v_usr.usr_intentosfallidos + 1 >= v_max then
            return jsonb_build_object('ok', false, 'mensaje', 'Usuario bloqueado por intentos fallidos. Contacte al administrador.');
        end if;
        return jsonb_build_object('ok', false, 'mensaje', v_msg_error,
            'intentos_restantes', v_max - (v_usr.usr_intentosfallidos + 1));
    end if;

    update usuarios
       set usr_intentosfallidos = 0, usr_ultimoacceso = now()
     where id_usuario = v_usr.id_usuario;
    perform fn_registrar_log('USUARIOS', 'LOGIN', null, null);

    return jsonb_build_object('ok', true, 'mensaje', 'Bienvenido.') || fn_usuario_perfil(v_usr.id_usuario);
end;
$$;

create or replace function sp_logout(p_id_usuario char(10), p_ip varchar default null)
returns void
language plpgsql volatile set search_path = public as $$
begin
    perform fn_set_usuario(p_id_usuario);
    if p_ip is not null then
        perform set_config('app.ip', p_ip, true);
    end if;
    perform fn_registrar_log('USUARIOS', 'LOGOUT', null, null);
end;
$$;

-- Cambio de clave por el propio usuario (valida la clave actual).
create or replace function sp_cambiar_clave(p_id_usuario char(10), p_clave_actual varchar, p_clave_nueva varchar)
returns void
language plpgsql volatile set search_path = public, extensions as $$
declare
    v_hash varchar;
    v_username varchar;
begin
    perform fn_set_usuario(p_id_usuario);
    select usr_passwordhash, usr_username into v_hash, v_username
    from usuarios where id_usuario = p_id_usuario and estado_usr = 'ACT';
    if v_username is null then
        raise exception 'Usuario no encontrado o no activo.';
    end if;
    if v_hash is null or extensions.crypt(coalesce(p_clave_actual, ''), v_hash) <> v_hash then
        raise exception 'La clave actual no es correcta.';
    end if;
    if p_clave_nueva = p_clave_actual then
        raise exception 'La nueva clave debe ser distinta de la actual.';
    end if;
    perform sp_usuario_establecer_clave(v_username, p_clave_nueva, false, p_id_usuario);
end;
$$;
