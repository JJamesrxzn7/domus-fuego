/* =========================================================================
   19 · Endurecer permisos de los roles públicos de Supabase (2026-12-08)

   Los roles anon (cualquiera con la clave pública de la web) y authenticated
   (cualquier sesión de Supabase Auth) tenían permisos de más que venían por
   defecto:
     - TRUNCATE, REFERENCES y TRIGGER sobre las tablas. TRUNCATE vacía una
       tabla entera y NO respeta RLS.
     - EXECUTE en ~96 funciones y procedimientos (sp_factura_*, sp_compra_*,
       fn_consumir_fefo…) por el permiso que PostgreSQL da a PUBLIC.
   Hoy RLS y la falta de SELECT/INSERT los frenaban, pero era una sola capa.
   Aquí se quitan todos y solo quedan los dos accesos que la web pública usa:
     - fn_menu_publico()   → leer la carta
     - sp_reserva_crear(…) → crear una reserva
   La API se conecta como postgres (dueño), así que no le afecta.
   También se cambian los privilegios por defecto: lo que se cree después
   nace cerrado para anon y authenticated.
   ========================================================================= */

-- Tablas, vistas y secuencias: nada para los roles públicos.
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- Funciones: fuera el permiso implícito de PUBLIC y el de los roles públicos.
revoke execute on all functions in schema public from public, anon, authenticated;

-- Solo lo que usa la web pública (con la clave anon).
do $$
declare f regprocedure;
begin
    for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.proname in ('fn_menu_publico', 'sp_reserva_crear')
    loop
        execute format('grant execute on function %s to anon', f);
    end loop;
end $$;

-- Lo que se cree en el futuro (por postgres) nace cerrado.
alter default privileges for role postgres in schema public revoke all on tables    from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke execute on functions from public, anon, authenticated;
