/* =========================================================================
   DOMUS FUEGO - Script 00: RESET (SOLO PARA DESARROLLO)
   ¡CUIDADO! Borra TODAS las tablas, vistas, funciones y secuencias del ERP
   y sus datos. Úsalo solo para volver a correr los scripts desde cero.
   No toca nada de Supabase (auth, storage) ni objetos ajenos al ERP.
   ========================================================================= */
do $$
declare
    v_obj record;
begin
    for v_obj in select viewname from pg_views where schemaname = 'public' and viewname like 'vw\_%' loop
        execute format('drop view if exists public.%I cascade', v_obj.viewname);
    end loop;

    for v_obj in
        select unnest(array[
            'proxcom', 'comandas', 'proxfacxmod', 'proxfac', 'facturas', 'reservas', 'clientes',
            'modificadoresxinsumos', 'productosxgrupos', 'modificadores', 'grupos_modificadores', 'recetas', 'productos_menu',
            'movimientos_inventario', 'insxaju', 'ajustes', 'lotes_insumos', 'producciones', 'recetas_subreceta',
            'insxrec', 'recepciones', 'insxoc', 'compras', 'insxprv', 'proveedores', 'conversiones_um', 'insumos',
            'ctaxasi', 'asientos', 'cuentas', 'tipo_cuenta', 'centros_costos', 'bancos',
            'log_auditoria', 'rolesxpermisos', 'permisos', 'usuariosxroles', 'roles', 'usuarios',
            'desxempxpag', 'descuentos', 'bonxempxpag', 'bonificaciones', 'pagxemp', 'pagos',
            'cargas', 'cargosxempleado', 'empleados', 'cargos', 'departamentos',
            'parametros', 'categorias', 'unidades_medida', 'ciudades']) as tabla
    loop
        execute format('drop table if exists public.%I cascade', v_obj.tabla);
    end loop;

    for v_obj in
        select p.oid::regprocedure as funcion
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public' and (p.proname like 'fn\_%' or p.proname like 'sp\_%')
    loop
        execute format('drop function if exists %s cascade', v_obj.funcion);
    end loop;

    for v_obj in select sequencename from pg_sequences where schemaname = 'public' and sequencename like 'seq\_%' loop
        execute format('drop sequence if exists public.%I cascade', v_obj.sequencename);
    end loop;
end;
$$;
