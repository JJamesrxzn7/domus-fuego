/* =========================================================================
   15 · Un documento aprobado, anulado o cerrado no se elimina (2026-12-07)

   Órdenes de compra, recepciones, ajustes, producciones, facturas, pagos y
   asientos: mientras están abiertos se pueden corregir; cuando ya se
   aprobaron, anularon o cerraron quedan como constancia. Desde entonces no
   se puede borrar ni el encabezado ni ninguna de sus líneas, venga el
   borrado del ERP, de la API o de alguien conectado directo a la base.

   La regla vale solo para DELETE. Los cambios de estado los hacen los
   procedimientos de aprobación y anulación, y esos sí deben poder escribir.

   Un mismo trigger sirve para todas las tablas. Sus argumentos dicen:
     1. tabla del documento (la misma tabla si es el encabezado),
     2. columna que lo identifica,
     3. columna de estado del documento,
     4. en adelante, los estados en que el documento sigue abierto.
   ========================================================================= */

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

-- La función nueva no queda expuesta a la clave pública.
do $$
begin
    revoke execute on function fn_trg_documento_cerrado() from public;
    if exists (select 1 from pg_roles where rolname = 'anon') then
        revoke execute on function fn_trg_documento_cerrado() from anon;
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        grant execute on function fn_trg_documento_cerrado() to authenticated;
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        grant execute on function fn_trg_documento_cerrado() to service_role;
    end if;
end;
$$;
