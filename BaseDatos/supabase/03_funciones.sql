/* =========================================================================
   DOMUS FUEGO - Script 03: FUNCIONES DE APOYO
   - Utilitarias (estados, márgenes, edad, IESS, nombres)
   - Parámetros del sistema
   - Núcleo de inventario: conversión de unidades, FEFO, costos de receta
   - Generación de asientos contables
   ========================================================================= */

/* -------------------------------------------------------------------------
   UTILITARIAS (equivalentes a Script-Funtions.sql)
   ------------------------------------------------------------------------- */

create or replace function fn_traducir_estado(p_codigo char(3))
returns varchar(20)
language sql
immutable
set search_path = public
as $$
    select case p_codigo
        when 'ACT' then 'Activo'
        when 'INA' then 'Inactivo'
        when 'ABI' then 'Abierto'
        when 'APR' then 'Aprobado'
        when 'ANU' then 'Anulado'
        when 'PEN' then 'Pendiente'
        when 'ERR' then 'Error'
        when 'REC' then 'Recibido'
        when 'ENT' then 'Entregado'
        when 'CAN' then 'Cancelado'
        when 'PRE' then 'En preparación'
        when 'AGO' then 'Agotado'
        when 'CAD' then 'Caducado'
        when 'CNF' then 'Confirmada'
        when 'ASI' then 'Asistió'
        when 'NAS' then 'No asistió'
        when 'BLO' then 'Bloqueado'
        else 'Desconocido'
    end;
$$;

-- Margen sobre el costo, en porcentaje.
create or replace function fn_calcular_margen(p_costo numeric, p_precio_venta numeric)
returns numeric(8,2)
language sql
immutable
set search_path = public
as $$
    select case when coalesce(p_costo, 0) = 0 then 100.00
                else round((p_precio_venta - p_costo) / p_costo * 100, 2) end;
$$;

-- Food cost: porcentaje del precio de venta (sin IVA) que representa el costo.
create or replace function fn_calcular_food_cost(p_costo numeric, p_precio_venta numeric)
returns numeric(8,2)
language sql
immutable
set search_path = public
as $$
    select case when coalesce(p_precio_venta, 0) = 0 then null
                else round(p_costo / p_precio_venta * 100, 2) end;
$$;

create or replace function fn_calcular_edad(p_fecha_nacimiento date)
returns int
language sql
stable
set search_path = public
as $$
    select date_part('year', age(current_date, p_fecha_nacimiento))::int;
$$;

-- Aporte personal al IESS (9.45%).
create or replace function fn_calcular_iess(p_sueldo numeric)
returns numeric(10,2)
language sql
immutable
set search_path = public
as $$
    select round(p_sueldo * 0.0945, 2);
$$;

create or replace function fn_formato_nombre(p_nombre1 text, p_nombre2 text, p_apellido1 text, p_apellido2 text)
returns varchar(130)
language sql
immutable
set search_path = public
as $$
    select concat_ws(' ',
        nullif(trim(p_nombre1), ''), nullif(trim(p_nombre2), ''),
        nullif(trim(p_apellido1), ''), nullif(trim(p_apellido2), ''));
$$;

/* -------------------------------------------------------------------------
   PARÁMETROS Y CONTEXTO
   ------------------------------------------------------------------------- */

create or replace function fn_parametro(p_clave varchar)
returns varchar
language plpgsql
stable
set search_path = public
as $$
declare
    v_valor varchar;
begin
    select par_valor into v_valor from parametros where par_clave = p_clave;
    if v_valor is null then
        raise exception 'Parámetro de sistema no configurado: %', p_clave;
    end if;
    return v_valor;
end;
$$;

-- Fecha actual en la zona horaria del restaurante (Supabase trabaja en UTC).
-- Igual que fn_parametro pero devuelve NULL si la clave no existe (para valores con respaldo).
create or replace function fn_parametro_opcional(p_clave varchar)
returns varchar
language sql
stable
set search_path = public
as $$
    select par_valor from parametros where par_clave = p_clave;
$$;

create or replace function fn_hoy()
returns date
language sql
stable
set search_path = public
as $$
    select (now() at time zone coalesce(
        (select par_valor from parametros where par_clave = 'ZONA_HORARIA'), 'America/Guayaquil'))::date;
$$;

-- Fija el usuario de la transacción actual (lo usan los procedimientos que reciben p_id_usuario).
create or replace function fn_set_usuario(p_id_usuario char(10))
returns void
language plpgsql
volatile
set search_path = public
as $$
begin
    if p_id_usuario is not null then
        perform set_config('app.id_usuario', p_id_usuario, true);
    end if;
end;
$$;

-- Registro manual en la bitácora (consultas, login, etc.).
create or replace function fn_registrar_log(
    p_tabla varchar, p_accion varchar, p_anterior jsonb default null, p_nuevo jsonb default null)
returns void
language plpgsql
volatile
set search_path = public
as $$
begin
    insert into log_auditoria (id_usuario, log_tablaafectada, log_accion, log_ip, log_valoranterior, log_valornuevo)
    values (fn_usuario_actual(), p_tabla, p_accion, nullif(current_setting('app.ip', true), ''), p_anterior, p_nuevo);
end;
$$;

/* -------------------------------------------------------------------------
   INVENTARIO: CONVERSIÓN DE UNIDADES
   Cantidad_Base = Cantidad x factor_conversion
   ------------------------------------------------------------------------- */
create or replace function fn_factor_conversion(p_id_insumo char(10), p_id_um char(3))
returns numeric
language plpgsql
stable
set search_path = public
as $$
declare
    v_um_base char(3);
    v_factor  numeric;
begin
    select id_um_base into v_um_base from insumos where id_insumo = p_id_insumo;
    if v_um_base is null then
        raise exception 'El insumo % no existe.', p_id_insumo;
    end if;
    if p_id_um = v_um_base then
        return 1;
    end if;
    select factor_conversion into v_factor
    from conversiones_um
    where id_insumo = p_id_insumo and id_um_origen = p_id_um and id_um_destino = v_um_base;
    if v_factor is null then
        raise exception 'No existe conversión de % a % para el insumo %.', p_id_um, v_um_base, p_id_insumo;
    end if;
    return v_factor;
end;
$$;

/* -------------------------------------------------------------------------
   INVENTARIO: SINCRONIZAR STOCK Y COSTO PROMEDIO DE UN INSUMO
   Stock = suma de lotes ACTIVOS; costo promedio ponderado de esos lotes.
   ------------------------------------------------------------------------- */
create or replace function fn_recalcular_insumo(p_id_insumo char(10))
returns void
language plpgsql
volatile
set search_path = public
as $$
declare
    v_stock numeric;
    v_valor numeric;
begin
    select coalesce(sum(lot_qty_disponible), 0), coalesce(sum(lot_qty_disponible * lot_costo_unitario), 0)
    into v_stock, v_valor
    from lotes_insumos
    where id_insumo = p_id_insumo and estado_lot = 'ACT';

    update insumos
    set ins_stock_actual = v_stock,
        ins_costo_promedio = case when v_stock > 0 then round(v_valor / v_stock, 4) else ins_costo_promedio end
    where id_insumo = p_id_insumo
      and (ins_stock_actual is distinct from v_stock
           or (v_stock > 0 and ins_costo_promedio is distinct from round(v_valor / v_stock, 4)));
end;
$$;

/* -------------------------------------------------------------------------
   INVENTARIO: DESCUENTO FEFO (First Expired, First Out)
   - Bloquea el insumo (SELECT ... FOR UPDATE) para que dos ventas simultáneas
     no dejen saldos negativos.
   - Consume primero el lote que caduca antes; lotes vencidos NO se usan
     (deben darse de baja con un ajuste por CADUCIDAD).
   - Registra el kárdex y devuelve el COSTO total consumido.
   ------------------------------------------------------------------------- */
-- Cantidad legible en la unidad base: 120 g, 1,5 kg, 60 ml, 2 L, 3 unid.
create or replace function fn_texto_cantidad(p_cantidad numeric, p_um char(3))
returns text
language plpgsql immutable set search_path = public as $$
declare
    v_x  numeric := coalesce(p_cantidad, 0);
    v_um text := upper(trim(p_um));
    v_u  text;
begin
    if v_um = 'GR' and abs(v_x) >= 1000 then v_x := v_x / 1000; v_u := 'kg';
    elsif v_um = 'GR' then v_u := 'g';
    elsif v_um = 'ML' and abs(v_x) >= 1000 then v_x := v_x / 1000; v_u := 'L';
    elsif v_um = 'ML' then v_u := 'ml';
    elsif v_um = 'UNI' then v_u := 'unid.';
    else v_u := lower(v_um);
    end if;
    return replace(trim(trailing '.' from trim(trailing '0' from round(v_x, 2)::text)), '.', ',') || ' ' || v_u;
end;
$$;

create or replace function fn_consumir_fefo(
    p_id_insumo char(10), p_cantidad numeric, p_tipo char(3), p_documento char(10))
returns numeric
language plpgsql
volatile
set search_path = public
as $$
declare
    v_insumo     record;
    v_lote       record;
    v_pendiente  numeric := round(p_cantidad, 2);
    v_tomar      numeric;
    v_costo      numeric := 0;
    v_disponible numeric;
    v_vencido    numeric;
    v_hoy        date := fn_hoy();
begin
    if v_pendiente <= 0 then
        return 0;
    end if;

    select id_insumo, ins_descripcion, id_um_base, ins_es_subreceta into v_insumo
    from insumos where id_insumo = p_id_insumo
    for update;

    select coalesce(sum(lot_qty_disponible), 0) into v_disponible
    from lotes_insumos
    where id_insumo = p_id_insumo and estado_lot = 'ACT' and lot_qty_disponible > 0
      and (lot_fecha_caducidad is null or lot_fecha_caducidad >= v_hoy);

    if v_disponible < v_pendiente then
        -- Mensaje para quien atiende: cuánto falta, en su unidad, y dónde se repone.
        select coalesce(sum(lot_qty_disponible), 0) into v_vencido
        from lotes_insumos
        where id_insumo = p_id_insumo and estado_lot = 'ACT' and lot_qty_disponible > 0
          and lot_fecha_caducidad < v_hoy;
        raise exception 'No hay suficiente "%" en bodega: se necesitan % y hay %. %',
            trim(v_insumo.ins_descripcion),
            fn_texto_cantidad(v_pendiente, v_insumo.id_um_base),
            rtrim(fn_texto_cantidad(v_disponible, v_insumo.id_um_base), '.'), -- "100 unid." antes del punto final
            case when v_insumo.ins_es_subreceta
                 then 'Prepara más en Inventario → Producción interna.'
                 else 'Compra más en Compras → Órdenes de compra.' end
            || case when v_vencido > 0
                 then ' Hay ' || fn_texto_cantidad(v_vencido, v_insumo.id_um_base) || ' vencidos que no se usan: dalos de baja con un ajuste de inventario.'
                 else '' end;
    end if;

    for v_lote in
        select id_lote, lot_qty_disponible, lot_costo_unitario
        from lotes_insumos
        where id_insumo = p_id_insumo and estado_lot = 'ACT' and lot_qty_disponible > 0
          and (lot_fecha_caducidad is null or lot_fecha_caducidad >= v_hoy)
        order by lot_fecha_caducidad nulls last, lot_fecha_ingreso, id_lote
        for update
    loop
        exit when v_pendiente <= 0;
        v_tomar := least(v_lote.lot_qty_disponible, v_pendiente);

        update lotes_insumos
        set lot_qty_disponible = lot_qty_disponible - v_tomar,
            estado_lot = case when lot_qty_disponible - v_tomar = 0 then 'AGO' else estado_lot end
        where id_lote = v_lote.id_lote;

        insert into movimientos_inventario (id_insumo, id_lote, mov_tipo, mov_documento, mov_cantidad, mov_costo_unitario)
        values (p_id_insumo, v_lote.id_lote, p_tipo, p_documento, -v_tomar, v_lote.lot_costo_unitario);

        v_costo := v_costo + v_tomar * v_lote.lot_costo_unitario;
        v_pendiente := v_pendiente - v_tomar;
    end loop;

    return round(v_costo, 4);
end;
$$;

-- Crea un lote nuevo y su movimiento de kárdex. Devuelve el id del lote.
create or replace function fn_crear_lote(
    p_id_insumo char(10), p_origen char(3), p_cantidad numeric, p_costo_unitario numeric,
    p_fecha_caducidad date, p_id_recibo char(10) default null, p_id_produccion char(10) default null,
    p_codigo_proveedor varchar default null, p_documento char(10) default null)
returns char(10)
language plpgsql
volatile
set search_path = public
as $$
declare
    v_id_lote char(10);
begin
    insert into lotes_insumos (id_insumo, lot_origen, id_recibo, id_produccion, lot_codigo_proveedor,
                               lot_fecha_ingreso, lot_fecha_caducidad, lot_qty_inicial, lot_qty_disponible,
                               lot_costo_unitario, estado_lot)
    values (p_id_insumo, p_origen, p_id_recibo, p_id_produccion, p_codigo_proveedor,
            fn_hoy(), p_fecha_caducidad, p_cantidad, p_cantidad, round(p_costo_unitario, 4), 'ACT')
    returning id_lote into v_id_lote;

    insert into movimientos_inventario (id_insumo, id_lote, mov_tipo, mov_documento, mov_cantidad, mov_costo_unitario)
    values (p_id_insumo, v_id_lote,
            case p_origen when 'PRD' then 'PRP' else p_origen end,
            coalesce(p_documento, p_id_recibo, p_id_produccion, v_id_lote),
            p_cantidad, round(p_costo_unitario, 4));

    return v_id_lote;
end;
$$;

/* -------------------------------------------------------------------------
   MENÚ: COSTO DE RECETA Y PRECIO SUGERIDO
   C_R = SUM( rec_Cantidad x (1 + merma/100) x ins_Costo_Promedio )
   Precio_Sugerido = C_R / Food_Cost_Objetivo
   ------------------------------------------------------------------------- */
create or replace function fn_costo_receta(p_id_producto char(10))
returns numeric(10,4)
language sql
stable
set search_path = public
as $$
    select coalesce(round(sum(r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100) * i.ins_costo_promedio), 4), 0)
    from recetas r
    join insumos i on i.id_insumo = r.id_insumo
    where r.id_producto = p_id_producto;
$$;

create or replace function fn_precio_sugerido(p_id_producto char(10))
returns numeric(10,2)
language sql
stable
set search_path = public
as $$
    select case when c.cat_food_cost_objetivo is null then null
                else round(p.pro_costo_receta / c.cat_food_cost_objetivo, 2) end
    from productos_menu p
    join categorias c on c.id_categoria = p.id_categoria
    where p.id_producto = p_id_producto;
$$;

-- Porciones que se pueden preparar con el stock vigente (sin lotes vencidos). NULL = sin receta.
create or replace function fn_disponibilidad_producto(p_id_producto char(10))
returns int
language sql
stable
set search_path = public
as $$
    select min(floor(coalesce(s.disponible, 0) / (r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100))))::int
    from recetas r
    left join lateral (
        select sum(l.lot_qty_disponible) as disponible
        from lotes_insumos l
        where l.id_insumo = r.id_insumo and l.estado_lot = 'ACT'
          and (l.lot_fecha_caducidad is null or l.lot_fecha_caducidad >= fn_hoy())
    ) s on true
    where r.id_producto = p_id_producto;
$$;

/* -------------------------------------------------------------------------
   CONTABILIDAD: GENERACIÓN DE ASIENTOS AUTOMÁTICOS
   Los asientos que nacen en otros módulos quedan en estado PEN.
   ------------------------------------------------------------------------- */
create or replace function fn_asiento_generar(p_descripcion varchar, p_origen char(3), p_documento char(10))
returns char(10)
language plpgsql
volatile
set search_path = public
as $$
declare
    v_id char(10);
begin
    insert into asientos (asi_descripcion, asi_origen, asi_documento, estado_asi)
    values (left(p_descripcion, 60), p_origen, p_documento, 'PEN')
    returning id_asiento into v_id;
    return v_id;
end;
$$;

-- Agrega una línea al asiento. p_cuenta puede ser el código de cuenta o una clave de PARAMETROS (CTA_...).
-- Las líneas con valor cero se omiten.
create or replace function fn_asiento_linea(
    p_id_asiento char(10), p_cuenta varchar, p_debe numeric, p_haber numeric, p_id_centrocosto char(10) default null)
returns void
language plpgsql
volatile
set search_path = public
as $$
declare
    v_cuenta varchar(15);
    v_estado char(3);
    v_linea  smallint;
begin
    if round(coalesce(p_debe, 0), 2) = 0 and round(coalesce(p_haber, 0), 2) = 0 then
        return;
    end if;
    v_cuenta := case when p_cuenta like 'CTA\_%' then fn_parametro(p_cuenta) else p_cuenta end;
    select estado_asi into v_estado from asientos where id_asiento = p_id_asiento;
    select coalesce(max(cxa_linea), 0) + 1 into v_linea from ctaxasi where id_asiento = p_id_asiento;

    insert into ctaxasi (id_asiento, cxa_linea, id_cuenta, id_centrocosto, cxa_debe, cxa_haber, estado_cxa)
    values (p_id_asiento, v_linea, v_cuenta, p_id_centrocosto,
            round(coalesce(p_debe, 0), 2), round(coalesce(p_haber, 0), 2), v_estado);
end;
$$;

-- Mayorización: suma los valores del asiento en la columna del mes (cue_debeMM / cue_haberMM).
create or replace function fn_mayorizar_asiento(p_id_asiento char(10))
returns void
language plpgsql
volatile
set search_path = public
as $$
declare
    v_mes  text;
    v_linea record;
begin
    select lpad(extract(month from asi_fechahora at time zone 'America/Guayaquil')::int::text, 2, '0')
    into v_mes
    from asientos where id_asiento = p_id_asiento;

    for v_linea in
        select id_cuenta, sum(cxa_debe) as debe, sum(cxa_haber) as haber
        from ctaxasi
        where id_asiento = p_id_asiento and estado_cxa <> 'ANU'
        group by id_cuenta
    loop
        execute format('update cuentas set cue_debe%1$s = cue_debe%1$s + $1, cue_haber%1$s = cue_haber%1$s + $2 where id_cuenta = $3', v_mes)
        using v_linea.debe, v_linea.haber, v_linea.id_cuenta;
    end loop;
end;
$$;
