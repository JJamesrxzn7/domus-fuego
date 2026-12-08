/* =========================================================================
   14 · Cantidades enteras en unidades contables y tarifa de IVA válida (2026-12-07)

   1. En unidades, cajas, botellas o paquetes (um_tipo UNIDAD o EMPAQUE) no
      se pide ni se recibe media caja: la cantidad va en números enteros.
      En kilos, libras o litros (MASA o VOLUMEN) se admiten decimales.
      Aplica a la orden de compra (insxoc) y a la recepción (insxrec).
   2. El parámetro IVA_TARIFA se escribe como proporción entre 0 y 1
      (0.15 = 15 %). Antes aceptaba cualquier texto: "15" habría cobrado
      1500 % y "abc" habría roto todas las facturas y compras.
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

-- Las funciones nuevas no quedan expuestas a la clave pública.
do $$
declare
    v_funcion text;
begin
    foreach v_funcion in array array[
        'fn_um_es_entera(char)',
        'fn_trg_cantidad_entera()',
        'fn_trg_parametros_validar()'] loop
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
