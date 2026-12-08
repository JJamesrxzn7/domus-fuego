/* =========================================================================
   17 · Mensaje claro cuando falta stock (2026-12-07)

   Antes: Stock insuficiente de "Ensalada fresca": se requieren 120.00 GR,
   disponibles 0 (sin contar lotes vencidos).
   Ahora: No hay suficiente "Ensalada fresca" en bodega: se necesitan 120 g
   y hay 0 g. Prepara más en Inventario → Producción interna.
   Las preparaciones (sub-recetas) se reponen con producción interna; lo
   demás, con una compra. Si hay lotes vencidos, se dice cuánto y qué hacer.
   ========================================================================= */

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
