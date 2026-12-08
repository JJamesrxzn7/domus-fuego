/* =========================================================================
   16 · Una recepción se confirma con todos sus insumos registrados (2026-12-07)

   Antes bastaba con registrar un insumo: los que bodega no registró
   quedaban cancelados sin aviso y sin motivo, como si el proveedor no los
   hubiera traído. Ahora cada línea debe tener lo recibido (más de 0) o,
   si no llegó, 0 con el motivo. Si no llegó nada, la recepción se cancela.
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
