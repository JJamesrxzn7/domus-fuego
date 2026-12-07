/* =========================================================================
   DOMUS FUEGO - Script 07: SEGURIDAD EN SUPABASE (RLS y permisos)
   -------------------------------------------------------------------------
   - Se activa Row Level Security en TODAS las tablas sin crear políticas:
     las claves públicas (anon / authenticated) no pueden leer ni escribir
     las tablas directamente.
   - La API (carpeta /API) se conecta con la service_role key o la cadena
     de conexión de Postgres, que no están sujetas a RLS.
   - La página web pública usa la clave anon y SOLO puede ejecutar:
       fn_menu_publico()   -> carta con precios (sin costos ni recetas)
       sp_reserva_crear()  -> registrar una reserva
   ========================================================================= */

do $$
declare
    v_tabla text;
begin
    foreach v_tabla in array array[
        'ciudades', 'unidades_medida', 'categorias', 'parametros',
        'departamentos', 'cargos', 'empleados', 'cargosxempleado', 'cargas',
        'pagos', 'pagxemp', 'bonificaciones', 'bonxempxpag', 'descuentos', 'desxempxpag',
        'usuarios', 'roles', 'usuariosxroles', 'permisos', 'rolesxpermisos', 'log_auditoria',
        'insumos', 'conversiones_um', 'proveedores', 'insxprv', 'compras', 'insxoc', 'recepciones', 'insxrec',
        'recetas_subreceta', 'producciones', 'lotes_insumos', 'ajustes', 'insxaju', 'movimientos_inventario',
        'productos_menu', 'recetas', 'grupos_modificadores', 'modificadores', 'productosxgrupos', 'modificadoresxinsumos',
        'clientes', 'facturas', 'proxfac', 'proxfacxmod', 'comandas', 'proxcom', 'reservas',
        'bancos', 'centros_costos', 'tipo_cuenta', 'cuentas', 'asientos', 'ctaxasi'
    ]
    loop
        execute format('alter table %I enable row level security', v_tabla);
    end loop;
end;
$$;

-- Las funciones del ERP (fn_* / sp_*) no quedan expuestas a la clave pública.
do $$
declare
    v_funcion regprocedure;
begin
    for v_funcion in
        select p.oid::regprocedure
        from pg_proc p
        join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public' and (p.proname like 'fn\_%' or p.proname like 'sp\_%')
    loop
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

    -- Funciones públicas para la página web
    if exists (select 1 from pg_roles where rolname = 'anon') then
        grant execute on function fn_menu_publico() to anon;
        grant execute on function sp_reserva_crear(varchar, varchar, date, time, int, varchar, varchar, varchar, char, char) to anon;
    end if;
end;
$$;

-- Login y gestión de claves: SOLO la API (service_role). Supabase permite
-- registrarse con la clave pública y quedar como "authenticated", así que
-- estas funciones no se le conceden a ese rol.
do $$
declare
    v_funcion text;
begin
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        foreach v_funcion in array array[
            'sp_login(varchar, varchar, varchar)',
            'sp_logout(char, varchar)',
            'sp_usuario_establecer_clave(varchar, varchar, boolean, char)',
            'sp_usuario_crear(char, varchar, varchar, varchar[], char)',
            'sp_cambiar_clave(char, varchar, varchar)',
            'fn_usuario_perfil(char)',
            'fn_usuario_tiene_permiso(char, varchar, varchar)'
        ] loop
            execute format('revoke execute on function %s from authenticated', v_funcion);
        end loop;
    end if;
end;
$$;
