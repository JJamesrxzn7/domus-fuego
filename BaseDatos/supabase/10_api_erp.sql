/* =========================================================================
   DOMUS FUEGO - Script 10: API DEL SISTEMA ADMINISTRATIVO (ERP)
   -------------------------------------------------------------------------
   El ERP (carpeta /FrontendAdmin) es HTML + CSS + JS y se conecta con la
   clave PÚBLICA de Supabase. No puede leer ni escribir tablas (RLS activo):
   todo pasa por estas funciones "puerta" (SECURITY DEFINER), que:
     1. Validan la SESIÓN (token aleatorio de 256 bits; en la base solo se
        guarda su hash SHA-256). Expira por inactividad y por tiempo máximo.
     2. Verifican el PERMISO del rol (módulo + acción) en CADA llamada.
     3. Solo operan sobre las 53 tablas registradas en fn_api_recursos(),
        con columnas validadas contra el catálogo (sin SQL inyectable).
     4. Fijan usuario e IP para la bitácora de auditoría (triggers).
     5. Traducen los errores de PostgreSQL a mensajes claros (código P0001,
        en "hint" va el campo afectado o SESION / PERMISO / CAMBIO_CLAVE).
   Funciones públicas (clave anon):  api_login, api_logout, api_sesion,
   api_cambiar_clave, api_esquema, api_listar, api_obtener, api_opciones,
   api_guardar, api_eliminar, api_accion, api_tablero.
   Las auxiliares fn_api_* NO se exponen.
   Es idempotente: se puede ejecutar varias veces.
   ========================================================================= */

/* -------------------------------------------------------------------------
   SESIONES
   ------------------------------------------------------------------------- */
create sequence if not exists seq_sesiones;

create table if not exists sesiones (
    id_sesion       char(10)     primary key default fn_generar_id('SES', 'seq_sesiones'),
    id_usuario      char(10)     not null references usuarios (id_usuario),
    ses_token_hash  char(64)     not null unique,
    ses_ip          varchar(45),
    ses_agente      varchar(200),
    ses_inicio      timestamptz  not null default now(),
    ses_ultimo_uso  timestamptz  not null default now(),
    ses_expira      timestamptz  not null,
    estado_ses      char(3)      not null default 'ACT'
        constraint chk_sesiones_estado check (estado_ses in ('ACT', 'CER', 'EXP'))
);
create index if not exists idx_sesiones_usuario on sesiones (id_usuario, estado_ses);
create index if not exists idx_log_ip_fecha on log_auditoria (log_ip, log_fechahora);
create index if not exists idx_log_fecha on log_auditoria (log_fechahora);
alter table sesiones enable row level security;

insert into parametros (par_clave, par_valor, par_descripcion) values
    ('SESION_MINUTOS_INACTIVIDAD', '30', 'Minutos sin actividad para cerrar la sesión del ERP'),
    ('SESION_HORAS_MAXIMAS', '12', 'Duración máxima de una sesión del ERP (horas)'),
    ('LOGIN_MAX_FALLOS_IP', '20', 'Intentos fallidos de login permitidos por IP cada 15 minutos')
on conflict (par_clave) do nothing;

-- Catálogos generales (ciudades, unidades, categorías, parámetros)
insert into permisos (prm_modulo, prm_accion, prm_descripcion) values
    ('CATALOGOS', 'VER', 'Ver catálogos generales'),
    ('CATALOGOS', 'EDITAR', 'Editar ciudades, unidades, categorías y parámetros')
on conflict (prm_modulo, prm_accion) do nothing;

insert into rolesxpermisos (id_rol, id_permiso)
select r.id_rol, p.id_permiso
from roles r cross join permisos p
where p.prm_modulo = 'CATALOGOS' and (p.prm_accion = 'VER' or r.rol_nombre = 'ADMINISTRADOR')
on conflict do nothing;

/* -------------------------------------------------------------------------
   REGISTRO DE RECURSOS (las 53 tablas y sus reglas)
     m   módulo de permisos          v  acción para leer (VER por defecto)
     e   acción para escribir        c  permite crear   u  permite editar
     d   eliminar: 'est' (inactivar con el campo estado) | 'fis' (borrar)
     ro  columnas de solo lectura (calculadas o cambiadas por procesos)
     rx  patrón de columnas de solo lectura
     oc  columnas que nunca se devuelven
     cond  solo se edita si el registro está en esos estados
     padre solo se tocan los detalles si el documento padre está en esos estados
     et  columnas que forman la etiqueta del registro (listas desplegables)
     f   columna de fecha para filtrar por rango    o  orden por defecto
   ------------------------------------------------------------------------- */
create or replace function fn_api_recursos()
returns jsonb language sql immutable set search_path = public as $$
select $json$
{
 "ciudades":        {"m":"CATALOGOS","e":"EDITAR","c":true,"u":true,"d":"fis","et":["ciu_descripcion"],"o":"ciu_descripcion"},
 "unidades_medida": {"m":"CATALOGOS","e":"EDITAR","c":true,"u":true,"d":"fis","et":["um_descripcion"],"o":"um_descripcion"},
 "categorias":      {"m":"CATALOGOS","e":"EDITAR","c":true,"u":true,"d":"est","et":["cat_nombre"],"o":"cat_orden"},
 "parametros":      {"m":"CATALOGOS","e":"EDITAR","c":false,"u":true,"d":null,"o":"par_clave"},

 "departamentos":   {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["dep_nombre"],"o":"dep_nombre"},
 "cargos":          {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["cgo_descripcion"],"o":"cgo_descripcion"},
 "empleados":       {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["emp_nombre1","emp_apellido1"],"o":"emp_apellido1"},
 "cargosxempleado": {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","o":"cxe_fecha_inicio desc","f":"cxe_fecha_inicio"},
 "cargas":          {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["car_nombre1","car_apellido1"],"o":"car_apellido1"},
 "pagos":           {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":null,"ro":["estado_pag"],"cond":{"col":"estado_pag","val":["ABI"]},"et":["pag_descripcion"],"o":"pag_fecha_inicio desc","f":"pag_fecha_inicio"},
 "pagxemp":         {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":false,"u":false,"d":null,"ro":["pxe_sueldo","pxe_bonificaciones","pxe_descuentos","pxe_valor_neto","estado_pxe"],"o":"id_pago desc"},
 "bonificaciones":  {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["bon_descripcion"],"o":"bon_descripcion"},
 "bonxempxpag":     {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":false,"u":false,"d":"fis","ro":["estado_bxe"],"padre":{"t":"pagos","fk":{"id_pago":"id_pago"},"col":"estado_pag","val":["ABI"]},"o":"bxe_fecha desc","f":"bxe_fecha"},
 "descuentos":      {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":true,"u":true,"d":"est","et":["des_descripcion"],"o":"des_descripcion"},
 "desxempxpag":     {"m":"TALENTO_HUMANO","e":"GESTIONAR","c":false,"u":false,"d":"fis","ro":["estado_dxe"],"padre":{"t":"pagos","fk":{"id_pago":"id_pago"},"col":"estado_pag","val":["ABI"]},"o":"dxe_fecha desc","f":"dxe_fecha"},

 "usuarios":        {"m":"SEGURIDAD","v":"ADMINISTRAR","e":"ADMINISTRAR","c":false,"u":true,"d":"est","oc":["usr_passwordhash","usr_tokenrecuperacion"],"ro":["id_empleado","usr_username","auth_uid","usr_intentosfallidos","usr_ultimoacceso","usr_fechacambioclave"],"et":["usr_username"],"o":"usr_username"},
 "roles":           {"m":"SEGURIDAD","v":"ADMINISTRAR","e":"ADMINISTRAR","c":true,"u":true,"d":"est","et":["rol_nombre"],"o":"rol_nombre"},
 "usuariosxroles":  {"m":"SEGURIDAD","v":"ADMINISTRAR","e":"ADMINISTRAR","c":true,"u":true,"d":"est","o":"id_usuario"},
 "permisos":        {"m":"SEGURIDAD","v":"ADMINISTRAR","e":"ADMINISTRAR","c":true,"u":true,"d":"est","et":["prm_modulo","prm_accion"],"o":"prm_modulo"},
 "rolesxpermisos":  {"m":"SEGURIDAD","v":"ADMINISTRAR","e":"ADMINISTRAR","c":true,"u":true,"d":"est","o":"id_rol"},
 "log_auditoria":   {"m":"SEGURIDAD","v":"AUDITAR","e":"AUDITAR","c":false,"u":false,"d":null,"o":"log_fechahora desc","f":"log_fechahora"},

 "insumos":         {"m":"INVENTARIO","e":"AJUSTAR","c":true,"u":true,"d":"est","ro":["ins_costo_promedio","ins_stock_actual"],"et":["ins_descripcion"],"o":"ins_descripcion"},
 "conversiones_um": {"m":"INVENTARIO","e":"AJUSTAR","c":true,"u":true,"d":"fis","o":"id_insumo"},
 "lotes_insumos":   {"m":"INVENTARIO","e":"AJUSTAR","c":false,"u":false,"d":null,"et":["id_lote","lot_qty_disponible"],"o":"lot_fecha_ingreso desc","f":"lot_fecha_ingreso"},
 "ajustes":         {"m":"INVENTARIO","e":"AJUSTAR","c":true,"u":true,"d":null,"ro":["aju_fechahora","aju_num_produc","estado_aju"],"cond":{"col":"estado_aju","val":["ABI"]},"et":["id_ajuste","aju_descripcion"],"o":"aju_fechahora desc","f":"aju_fechahora"},
 "insxaju":         {"m":"INVENTARIO","e":"AJUSTAR","c":false,"u":false,"d":"fis","ro":["ixa_qty_ajustada","estado_ixa"],"padre":{"t":"ajustes","fk":{"id_ajuste":"id_ajuste"},"col":"estado_aju","val":["ABI"]},"o":"id_ajuste desc"},
 "movimientos_inventario": {"m":"INVENTARIO","e":"AJUSTAR","c":false,"u":false,"d":null,"o":"mov_fechahora desc","f":"mov_fechahora"},
 "producciones":    {"m":"INVENTARIO","e":"PRODUCIR","c":false,"u":true,"d":null,"ro":["id_insumo","prd_cantidad","prd_fechahora","prd_costo_total","estado_prd"],"cond":{"col":"estado_prd","val":["ABI"]},"et":["id_produccion"],"o":"prd_fechahora desc","f":"prd_fechahora"},
 "recetas_subreceta": {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"fis","o":"id_subreceta"},

 "proveedores":     {"m":"COMPRAS","e":"CREAR","c":true,"u":true,"d":"est","et":["prv_nombre"],"o":"prv_nombre"},
 "insxprv":         {"m":"COMPRAS","e":"CREAR","c":true,"u":false,"d":"fis","o":"id_proveedor"},
 "compras":         {"m":"COMPRAS","e":"CREAR","c":true,"u":true,"d":null,"ro":["oc_fecha","oc_subtotal","oc_iva","oc_total","estado_oc"],"cond":{"col":"estado_oc","val":["ABI"]},"et":["id_compra"],"o":"oc_fecha desc","f":"oc_fecha"},
 "insxoc":          {"m":"COMPRAS","e":"CREAR","c":false,"u":false,"d":"fis","ro":["ixo_subtotal","estado_ixo"],"padre":{"t":"compras","fk":{"id_compra":"id_compra"},"col":"estado_oc","val":["ABI"]},"o":"id_compra desc"},
 "recepciones":     {"m":"RECEPCIONES","e":"RECIBIR","c":false,"u":true,"d":null,"ro":["id_compra","rec_fechahora","rec_num_produc","estado_rec"],"cond":{"col":"estado_rec","val":["PEN"]},"et":["id_recibo"],"o":"rec_fechahora desc","f":"rec_fechahora"},
 "insxrec":         {"m":"RECEPCIONES","e":"RECIBIR","c":false,"u":false,"d":null,"o":"id_recibo desc"},

 "productos_menu":  {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"est","ro":["pro_costo_receta"],"et":["pro_descripcion"],"o":"pro_orden"},
 "recetas":         {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"fis","o":"id_producto"},
 "grupos_modificadores": {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"est","et":["gmo_nombre"],"o":"gmo_nombre"},
 "modificadores":   {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"est","et":["mod_nombre"],"o":"mod_orden"},
 "productosxgrupos": {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"fis","o":"pxg_orden"},
 "modificadoresxinsumos": {"m":"MENU","e":"EDITAR","c":true,"u":true,"d":"fis","o":"id_modificador"},

 "clientes":        {"m":"VENTAS","e":"FACTURAR","c":true,"u":true,"d":"est","et":["cli_nombre"],"o":"cli_nombre"},
 "facturas":        {"m":"VENTAS","e":"FACTURAR","c":false,"u":true,"d":null,"ro":["id_empleado","fac_fecha","fac_subtotal","fac_descuento","fac_iva","fac_total","fac_costo_total","estado_fac"],"cond":{"col":"estado_fac","val":["ABI"]},"et":["id_factura"],"o":"fac_fecha desc","f":"fac_fecha"},
 "proxfac":         {"m":"VENTAS","e":"FACTURAR","c":false,"u":false,"d":"fis","ro":["pxf_subtotal","pxf_costo","estado_pxf"],"padre":{"t":"facturas","fk":{"id_factura":"id_factura"},"col":"estado_fac","val":["ABI"]},"o":"pxf_linea"},
 "proxfacxmod":     {"m":"VENTAS","e":"FACTURAR","c":false,"u":false,"d":null,"o":"pxf_linea"},
 "comandas":        {"m":"COMANDAS","e":"DESPACHAR","c":false,"u":false,"d":null,"et":["id_comanda"],"o":"com_fechahora desc","f":"com_fechahora"},
 "proxcom":         {"m":"COMANDAS","e":"DESPACHAR","c":false,"u":false,"d":null,"o":"pxf_linea"},
 "reservas":        {"m":"RESERVAS","e":"GESTIONAR","c":false,"u":true,"d":null,"ro":["id_cliente","res_telefono","res_origen","res_fecha_registro","id_empleado","res_motivo_cancelacion","estado_res"],"cond":{"col":"estado_res","val":["PEN","CNF"]},"o":"res_fecha desc","f":"res_fecha"},

 "bancos":          {"m":"CONTABILIDAD","e":"REGISTRAR","c":true,"u":true,"d":"est","et":["ban_nombre"],"o":"ban_nombre"},
 "centros_costos":  {"m":"CONTABILIDAD","e":"REGISTRAR","c":true,"u":true,"d":"est","et":["cco_nombre"],"o":"cco_nombre"},
 "tipo_cuenta":     {"m":"CONTABILIDAD","e":"REGISTRAR","c":true,"u":true,"d":"fis","et":["tip_descripcion"],"o":"id_tipo_cta"},
 "cuentas":         {"m":"CONTABILIDAD","e":"REGISTRAR","c":true,"u":true,"d":"est","rx":"^cue_(debe|haber)[0-9]{2}$","et":["id_cuenta","cue_descripcion"],"o":"id_cuenta"},
 "asientos":        {"m":"CONTABILIDAD","e":"REGISTRAR","c":true,"u":true,"d":null,"ro":["asi_total_debe","asi_total_haber","asi_fechahora","asi_origen","asi_documento","estado_asi"],"cond":{"col":"estado_asi","val":["ABI","PEN","ERR"]},"et":["id_asiento","asi_descripcion"],"o":"asi_fechahora desc","f":"asi_fechahora"},
 "ctaxasi":         {"m":"CONTABILIDAD","e":"REGISTRAR","c":false,"u":false,"d":"fis","ro":["estado_cxa"],"padre":{"t":"asientos","fk":{"id_asiento":"id_asiento"},"col":"estado_asi","val":["ABI","PEN","ERR"]},"o":"cxa_linea"}
}
$json$::jsonb;
$$;

/* Acciones de negocio (aprobar, anular, agregar líneas…): tabla, permiso y parámetros. */
create or replace function fn_api_acciones()
returns jsonb language sql immutable set search_path = public as $$
select $json$
{
 "compra_crear":              {"t":"compras","m":"COMPRAS","a":"CREAR"},
 "compra_agregar_insumo":     {"t":"compras","m":"COMPRAS","a":"CREAR"},
 "compra_aprobar":            {"t":"compras","m":"COMPRAS","a":"APROBAR"},
 "compra_anular":             {"t":"compras","m":"COMPRAS","a":"ANULAR"},
 "recepcion_registrar_linea": {"t":"recepciones","m":"RECEPCIONES","a":"RECIBIR"},
 "recepcion_recibir":         {"t":"recepciones","m":"RECEPCIONES","a":"RECIBIR"},
 "recepcion_cancelar":        {"t":"recepciones","m":"RECEPCIONES","a":"RECIBIR"},
 "inventario_inicial":        {"t":"lotes_insumos","m":"INVENTARIO","a":"AJUSTAR"},
 "ajuste_agregar_lote":       {"t":"ajustes","m":"INVENTARIO","a":"AJUSTAR"},
 "ajuste_aprobar":            {"t":"ajustes","m":"INVENTARIO","a":"APROBAR_AJUSTE"},
 "ajuste_anular":             {"t":"ajustes","m":"INVENTARIO","a":"APROBAR_AJUSTE"},
 "produccion_crear":          {"t":"producciones","m":"INVENTARIO","a":"PRODUCIR"},
 "produccion_aprobar":        {"t":"producciones","m":"INVENTARIO","a":"PRODUCIR"},
 "produccion_anular":         {"t":"producciones","m":"INVENTARIO","a":"PRODUCIR"},
 "factura_crear":             {"t":"facturas","m":"VENTAS","a":"FACTURAR"},
 "factura_agregar_producto":  {"t":"facturas","m":"VENTAS","a":"FACTURAR"},
 "factura_descuento":         {"t":"facturas","m":"VENTAS","a":"FACTURAR"},
 "factura_enviar":            {"t":"facturas","m":"VENTAS","a":"FACTURAR"},
 "factura_aprobar":           {"t":"facturas","m":"VENTAS","a":"APROBAR"},
 "factura_anular":            {"t":"facturas","m":"VENTAS","a":"ANULAR"},
 "comanda_preparar":          {"t":"comandas","m":"COMANDAS","a":"DESPACHAR"},
 "comanda_entregar":          {"t":"comandas","m":"COMANDAS","a":"DESPACHAR"},
 "comanda_cancelar":          {"t":"comandas","m":"COMANDAS","a":"DESPACHAR"},
 "reserva_crear":             {"t":"reservas","m":"RESERVAS","a":"GESTIONAR"},
 "reserva_confirmar":         {"t":"reservas","m":"RESERVAS","a":"GESTIONAR"},
 "reserva_cancelar":          {"t":"reservas","m":"RESERVAS","a":"GESTIONAR"},
 "reserva_asistio":           {"t":"reservas","m":"RESERVAS","a":"GESTIONAR"},
 "reserva_no_asistio":        {"t":"reservas","m":"RESERVAS","a":"GESTIONAR"},
 "pago_generar_nomina":       {"t":"pagos","m":"TALENTO_HUMANO","a":"GESTIONAR"},
 "pago_agregar_bonificacion": {"t":"pagos","m":"TALENTO_HUMANO","a":"GESTIONAR"},
 "pago_agregar_descuento":    {"t":"pagos","m":"TALENTO_HUMANO","a":"GESTIONAR"},
 "pago_aprobar":              {"t":"pagos","m":"TALENTO_HUMANO","a":"APROBAR_ROL"},
 "pago_anular":               {"t":"pagos","m":"TALENTO_HUMANO","a":"APROBAR_ROL"},
 "asiento_agregar_linea":     {"t":"asientos","m":"CONTABILIDAD","a":"REGISTRAR"},
 "asiento_aprobar":           {"t":"asientos","m":"CONTABILIDAD","a":"APROBAR"},
 "asiento_reabrir":           {"t":"asientos","m":"CONTABILIDAD","a":"APROBAR"},
 "asiento_anular":            {"t":"asientos","m":"CONTABILIDAD","a":"APROBAR"},
 "usuario_crear":             {"t":"usuarios","m":"SEGURIDAD","a":"ADMINISTRAR"},
 "usuario_restablecer_clave": {"t":"usuarios","m":"SEGURIDAD","a":"ADMINISTRAR"},
 "usuario_desbloquear":       {"t":"usuarios","m":"SEGURIDAD","a":"ADMINISTRAR"},
 "usuario_cerrar_sesiones":   {"t":"usuarios","m":"SEGURIDAD","a":"ADMINISTRAR"}
}
$json$::jsonb;
$$;

/* -------------------------------------------------------------------------
   AUXILIARES
   ------------------------------------------------------------------------- */

-- Error controlado: mensaje para el usuario + pista (campo o tipo de error).
create or replace function fn_api_falla(p_mensaje text, p_pista text default null)
returns void language plpgsql set search_path = public as $$
begin
    raise exception using errcode = 'P0001', message = p_mensaje, hint = coalesce(p_pista, '');
end;
$$;

-- IP del cliente desde las cabeceras que entrega la API de Supabase.
create or replace function fn_api_ip()
returns varchar language plpgsql stable set search_path = public as $$
declare
    v_h jsonb;
    v_ip text;
begin
    begin
        v_h := nullif(current_setting('request.headers', true), '')::jsonb;
    exception when others then
        v_h := null;
    end;
    v_ip := trim(coalesce(v_h ->> 'cf-connecting-ip', split_part(v_h ->> 'x-forwarded-for', ',', 1), v_h ->> 'x-real-ip'));
    if v_ip ~ '^[0-9a-fA-F:.]{3,45}$' then
        return v_ip;
    end if;
    return null;
end;
$$;

create or replace function fn_api_agente()
returns varchar language plpgsql stable set search_path = public as $$
begin
    return left(nullif(current_setting('request.headers', true), '')::jsonb ->> 'user-agent', 200);
exception when others then
    return null;
end;
$$;

create or replace function fn_api_hash(p_token text)
returns char(64) language sql immutable set search_path = public, extensions as $$
    select encode(extensions.digest(p_token, 'sha256'), 'hex')::char(64);
$$;

-- Valida la sesión y fija usuario e IP de la transacción. Devuelve el id del usuario.
create or replace function fn_api_autenticar(p_token text, p_permitir_cambio boolean default false)
returns char(10) language plpgsql volatile set search_path = public as $$
declare
    v_s record;
    v_inactividad int := coalesce(fn_parametro_opcional('SESION_MINUTOS_INACTIVIDAD')::int, 30);
begin
    if p_token is null or p_token !~ '^[0-9a-f]{64}$' then
        perform fn_api_falla('Tu sesión no es válida. Ingresa nuevamente.', 'SESION');
    end if;

    select s.id_sesion, s.id_usuario, s.ses_ultimo_uso, s.ses_expira, u.estado_usr, u.usr_requierecambioclave
      into v_s
      from sesiones s join usuarios u on u.id_usuario = s.id_usuario
     where s.ses_token_hash = fn_api_hash(p_token) and s.estado_ses = 'ACT';

    if not found then
        perform fn_api_falla('Tu sesión terminó. Ingresa nuevamente.', 'SESION');
    end if;
    if v_s.ses_expira < now() or v_s.ses_ultimo_uso < now() - make_interval(mins => v_inactividad) then
        perform fn_api_falla('Tu sesión expiró por inactividad. Ingresa nuevamente.', 'SESION');
    end if;
    if v_s.estado_usr <> 'ACT' then
        perform fn_api_falla('Tu usuario está inactivo o bloqueado. Contacta al administrador.', 'SESION');
    end if;
    if v_s.usr_requierecambioclave and not p_permitir_cambio then
        perform fn_api_falla('Debes cambiar tu clave antes de continuar.', 'CAMBIO_CLAVE');
    end if;

    -- Actualiza la última actividad (como máximo una vez por minuto).
    if v_s.ses_ultimo_uso < now() - interval '1 minute' then
        update sesiones set ses_ultimo_uso = now() where id_sesion = v_s.id_sesion;
    end if;

    perform set_config('app.id_usuario', v_s.id_usuario, true);
    if fn_api_ip() is not null then
        perform set_config('app.ip', fn_api_ip(), true);
    end if;
    return v_s.id_usuario;
end;
$$;

create or replace function fn_api_exigir(p_id_usuario char(10), p_modulo varchar, p_accion varchar)
returns void language plpgsql stable set search_path = public as $$
begin
    if not fn_usuario_tiene_permiso(p_id_usuario, p_modulo, p_accion) then
        perform fn_api_falla(format('No tienes permiso para esta acción (%s / %s).', p_modulo, p_accion), 'PERMISO');
    end if;
end;
$$;

-- Configuración de una tabla registrada (o error si no existe).
create or replace function fn_api_rec(p_tabla text)
returns jsonb language plpgsql stable set search_path = public as $$
declare
    v jsonb := fn_api_recursos() -> p_tabla;
begin
    if v is null then
        perform fn_api_falla('La sección solicitada no existe.', 'RECURSO');
    end if;
    return v;
end;
$$;

-- Columnas de la clave primaria, en orden.
create or replace function fn_api_pk(p_tabla text)
returns text[] language sql stable set search_path = public as $$
    select array_agg(a.attname::text order by k.ord)
    from pg_index i
    cross join lateral unnest(i.indkey::int2[]) with ordinality as k(attnum, ord)
    join pg_attribute a on a.attrelid = i.indrelid and a.attnum = k.attnum
    where i.indrelid = ('public.' || p_tabla)::regclass and i.indisprimary;
$$;

-- Todas las columnas reales de la tabla.
create or replace function fn_api_cols(p_tabla text)
returns text[] language sql stable set search_path = public as $$
    select array_agg(a.attname::text order by a.attnum)
    from pg_attribute a
    where a.attrelid = ('public.' || p_tabla)::regclass and a.attnum > 0 and not a.attisdropped;
$$;

-- Columnas que el cliente puede ver (sin las ocultas).
create or replace function fn_api_cols_visibles(p_tabla text)
returns text[] language sql stable set search_path = public as $$
    select array_agg(c) from unnest(fn_api_cols(p_tabla)) as c
    where not coalesce((fn_api_recursos() -> p_tabla -> 'oc') ? c, false);
$$;

-- ¿Columna de solo lectura? (user_id, ocultas, lista ro y patrón rx)
create or replace function fn_api_es_ro(p_rec jsonb, p_col text)
returns boolean language sql immutable set search_path = public as $$
    select p_col = 'user_id'
        or coalesce(p_rec -> 'ro' ? p_col, false)
        or coalesce(p_rec -> 'oc' ? p_col, false)
        or (p_rec ->> 'rx' is not null and p_col ~ (p_rec ->> 'rx'));
$$;

-- Tabla de la que sale la etiqueta de una columna (FK simple, o tabla cuyo PK se llama igual).
create or replace function fn_api_fks(p_tabla text)
returns jsonb language sql stable set search_path = public as $$
    with pk_simple as (
        select c.relname::text as tabla, a.attname::text as col
        from pg_index i
        join pg_class c on c.oid = i.indrelid and c.relnamespace = 'public'::regnamespace
        join pg_attribute a on a.attrelid = i.indrelid and a.attnum = i.indkey[0]
        where i.indisprimary and i.indnatts = 1
    ),
    directas as (
        select a.attname::text as col, rt.relname::text as tabla, ra.attname::text as ref
        from pg_constraint k
        join pg_class rt on rt.oid = k.confrelid
        cross join lateral unnest(k.conkey, k.confkey) as x(ck, fk)
        join pg_attribute a on a.attrelid = k.conrelid and a.attnum = x.ck
        join pg_attribute ra on ra.attrelid = k.confrelid and ra.attnum = x.fk
        where k.contype = 'f' and k.conrelid = ('public.' || p_tabla)::regclass
    ),
    candidatas as (
        -- 1) FK directa a una tabla cuyo PK es esa sola columna
        select d.col, d.tabla, d.ref, 1 as prioridad
        from directas d join pk_simple p on p.tabla = d.tabla and p.col = d.ref
        union all
        -- 2) FK compuesta: se busca la tabla cuyo PK simple tiene el mismo nombre
        select d.col, p.tabla, p.col, 2
        from directas d join pk_simple p on p.col = d.col and p.tabla <> p_tabla
        union all
        -- 3) Auditoría: user_id e id_usuario apuntan a usuarios
        select c, 'usuarios', 'id_usuario', 3
        from unnest(fn_api_cols(p_tabla)) as c
        where c in ('user_id', 'id_usuario') and p_tabla not in ('usuarios')
    )
    select coalesce(jsonb_object_agg(col, jsonb_build_object('t', tabla, 'c', ref)), '{}'::jsonb)
    from (select distinct on (col) col, tabla, ref from candidatas
          where fn_api_recursos() -> tabla -> 'et' is not null
          order by col, prioridad) x;
$$;

-- Expresión SQL de la etiqueta de una tabla (columnas validadas del registro).
create or replace function fn_api_expr_etiqueta(p_tabla text, p_alias text default 't')
returns text language sql stable set search_path = public as $$
    select 'concat_ws('' · '', ' || string_agg(format('%I.%I', p_alias, c), ', ') || ')'
    from jsonb_array_elements_text(fn_api_recursos() -> p_tabla -> 'et') as c
    where c = any (fn_api_cols(p_tabla));
$$;

-- Condición WHERE para la clave primaria a partir de un JSON {col: valor}.
create or replace function fn_api_where_pk(p_tabla text, p_pk jsonb, p_alias text default 't')
returns text language plpgsql stable set search_path = public as $$
declare
    v_col text;
    v_sql text := '';
begin
    if p_pk is null or jsonb_typeof(p_pk) <> 'object' then
        perform fn_api_falla('No se indicó qué registro se quiere usar.', 'PK');
    end if;
    foreach v_col in array fn_api_pk(p_tabla) loop
        if p_pk ->> v_col is null then
            perform fn_api_falla('No se indicó qué registro se quiere usar.', 'PK');
        end if;
        v_sql := v_sql || case when v_sql = '' then '' else ' and ' end
                 || format('%I.%I = %L', p_alias, v_col, left(p_pk ->> v_col, 60));
    end loop;
    return v_sql;
end;
$$;

-- Columna de una restricción (para señalar el campo con error).
create or replace function fn_api_col_restriccion(p_restriccion text)
returns text language sql stable set search_path = public as $$
    select a.attname::text
    from pg_constraint k
    join pg_attribute a on a.attrelid = k.conrelid and a.attnum = k.conkey[array_length(k.conkey, 1)]
    where k.conname = p_restriccion and k.connamespace = 'public'::regnamespace
    limit 1;
$$;

-- Traduce un error de PostgreSQL a un mensaje claro y lo vuelve a lanzar.
create or replace function fn_api_relanzar(p_estado text, p_mensaje text, p_restriccion text, p_columna text, p_pista text)
returns void language plpgsql set search_path = public as $$
declare
    v_col text := coalesce(nullif(p_columna, ''), fn_api_col_restriccion(p_restriccion));
begin
    case
        when p_estado = 'P0001' then
            perform fn_api_falla(p_mensaje, nullif(p_pista, ''));
        when p_estado = '23505' then
            perform fn_api_falla('Ya existe un registro con ese dato. Revisa que no esté duplicado.', v_col);
        when p_estado = '23503' and p_mensaje ilike '%still referenced%' then
            perform fn_api_falla('No se puede eliminar porque otros registros lo usan. Puedes inactivarlo.', null);
        when p_estado = '23503' then
            perform fn_api_falla('El valor elegido ya no existe. Actualiza la página y elige otro.', v_col);
        when p_estado = '23502' then
            perform fn_api_falla('Falta completar un campo obligatorio.', v_col);
        when p_estado = '23514' then
            perform fn_api_falla('Uno de los valores no cumple las reglas permitidas.', v_col);
        when p_estado = '22001' then
            perform fn_api_falla('Uno de los textos es demasiado largo.', v_col);
        when p_estado = '22003' then
            perform fn_api_falla('Uno de los números está fuera del rango permitido.', v_col);
        when p_estado in ('22P02', '22007', '22008', '22018', '22023') then
            perform fn_api_falla('Uno de los datos no tiene el formato correcto.', v_col);
        when p_estado = '40P01' or p_estado = '55P03' then
            perform fn_api_falla('Otro usuario está modificando este registro. Intenta de nuevo.', null);
        else
            raise warning 'API ERP error % : %', p_estado, p_mensaje;
            perform fn_api_falla('Ocurrió un error inesperado en el servidor. Intenta de nuevo.', 'SERVIDOR');
    end case;
end;
$$;

-- Limpia el JSON recibido: recorta textos, '' -> null, quita caracteres de control.
create or replace function fn_api_limpiar(p_datos jsonb)
returns jsonb language sql immutable set search_path = public as $$
    select coalesce(jsonb_object_agg(k,
        case when jsonb_typeof(v) = 'string' then
                 coalesce(to_jsonb(nullif(trim(regexp_replace(v #>> '{}', '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '', 'g')), '')), 'null'::jsonb)
             else v end), '{}'::jsonb)
    from jsonb_each(coalesce(p_datos, '{}'::jsonb)) as e(k, v);
$$;

-- Revisa que el documento padre permita modificar sus líneas.
create or replace function fn_api_revisar_padre(p_rec jsonb, p_fila jsonb)
returns void language plpgsql stable set search_path = public as $$
declare
    v_padre jsonb := p_rec -> 'padre';
    v_where text := '';
    v_estado text;
    v_hijo text;
begin
    if v_padre is null then return; end if;
    for v_hijo in select jsonb_object_keys(v_padre -> 'fk') loop
        v_where := v_where || case when v_where = '' then '' else ' and ' end
                   || format('%I = %L', v_padre -> 'fk' ->> v_hijo, p_fila ->> v_hijo);
    end loop;
    execute format('select %I::text from %I where %s', v_padre ->> 'col', v_padre ->> 't', v_where) into v_estado;
    if v_estado is null then
        perform fn_api_falla('El documento al que pertenece esta línea no existe.', null);
    end if;
    if not (v_padre -> 'val') ? v_estado then
        perform fn_api_falla(format('El documento está %s: ya no se pueden modificar sus líneas.', lower(fn_traducir_estado(v_estado))), null);
    end if;
end;
$$;

-- Reglas especiales que protegen al sistema de quedarse sin administrador.
create or replace function fn_api_proteger(p_tabla text, p_usuario char(10), p_fila jsonb, p_nuevo jsonb)
returns void language plpgsql stable set search_path = public as $$
begin
    if p_tabla = 'usuarios' and p_fila ->> 'id_usuario' = p_usuario
       and coalesce(p_nuevo ->> 'estado_usr', 'ACT') <> 'ACT' then
        perform fn_api_falla('No puedes desactivar tu propio usuario.', 'estado_usr');
    end if;
    if p_tabla = 'roles' and p_fila ->> 'rol_nombre' = 'ADMINISTRADOR'
       and (coalesce(p_nuevo ->> 'estado_rol', 'ACT') <> 'ACT' or coalesce(p_nuevo ->> 'rol_nombre', 'ADMINISTRADOR') <> 'ADMINISTRADOR') then
        perform fn_api_falla('El rol ADMINISTRADOR no se puede renombrar ni desactivar.', 'rol_nombre');
    end if;
    if p_tabla = 'usuariosxroles' and p_fila ->> 'id_usuario' = p_usuario
       and (select rol_nombre from roles where id_rol = p_fila ->> 'id_rol') = 'ADMINISTRADOR'
       and (coalesce(p_nuevo ->> 'estado_uxr', 'ACT') <> 'ACT' or coalesce(p_nuevo ->> 'id_rol', p_fila ->> 'id_rol') <> p_fila ->> 'id_rol') then
        perform fn_api_falla('No puedes quitarte tu propio rol de ADMINISTRADOR.', 'id_rol');
    end if;
    if p_tabla = 'reservas' and p_nuevo ? 'res_fecha' and (p_nuevo ->> 'res_fecha')::date < fn_hoy() then
        perform fn_api_falla('La fecha de la reserva no puede ser anterior a hoy.', 'res_fecha');
    end if;
end;
$$;

-- Reglas de la clave: 8 a 72 caracteres, con letras y números.
create or replace function fn_api_validar_clave(p_clave text, p_campo text default 'clave')
returns void language plpgsql immutable set search_path = public as $$
begin
    if p_clave is null or length(p_clave) < 8 then
        perform fn_api_falla('La clave debe tener al menos 8 caracteres.', p_campo);
    end if;
    if length(p_clave) > 72 then
        perform fn_api_falla('La clave puede tener máximo 72 caracteres.', p_campo);
    end if;
    if p_clave !~ '[A-Za-zÁÉÍÓÚáéíóúÑñ]' or p_clave !~ '[0-9]' then
        perform fn_api_falla('La clave debe combinar letras y números.', p_campo);
    end if;
end;
$$;

/* =========================================================================
   FUNCIONES PÚBLICAS
   ========================================================================= */

/* ----------------------------- LOGIN ----------------------------------- */
create or replace function api_login(p_usuario text, p_clave text)
returns jsonb language plpgsql volatile security definer set search_path = public, extensions as $$
declare
    v_ip      varchar := fn_api_ip();
    v_fallos  int;
    v_max_ip  int := coalesce(fn_parametro_opcional('LOGIN_MAX_FALLOS_IP')::int, 20);
    v_r       jsonb;
    v_token   text;
begin
    if p_usuario is null or length(trim(p_usuario)) < 3 or length(p_usuario) > 50
       or p_clave is null or length(p_clave) = 0 or length(p_clave) > 72 then
        return jsonb_build_object('ok', false, 'mensaje', 'Usuario o clave incorrectos.');
    end if;

    if v_ip is not null then
        select count(*) into v_fallos from log_auditoria
         where log_accion = 'LOGIN_FAIL' and log_ip = v_ip and log_fechahora > now() - interval '15 minutes';
        if v_fallos >= v_max_ip then
            return jsonb_build_object('ok', false, 'mensaje', 'Demasiados intentos fallidos desde tu red. Espera 15 minutos.');
        end if;
    end if;

    v_r := sp_login(p_usuario, p_clave, v_ip);
    if not coalesce((v_r ->> 'ok')::boolean, false) then
        return jsonb_build_object('ok', false, 'mensaje', v_r ->> 'mensaje', 'intentos_restantes', v_r -> 'intentos_restantes');
    end if;

    v_token := encode(extensions.gen_random_bytes(32), 'hex');
    insert into sesiones (id_usuario, ses_token_hash, ses_ip, ses_agente, ses_expira)
    values (v_r ->> 'id_usuario', fn_api_hash(v_token), v_ip, fn_api_agente(),
            now() + make_interval(hours => coalesce(fn_parametro_opcional('SESION_HORAS_MAXIMAS')::int, 12)));

    return jsonb_build_object('ok', true, 'token', v_token, 'perfil', fn_usuario_perfil(v_r ->> 'id_usuario'));
exception when others then
    raise warning 'api_login: % %', sqlstate, sqlerrm;
    return jsonb_build_object('ok', false, 'mensaje', 'No se pudo iniciar sesión por un problema del servidor. Intenta de nuevo.');
end;
$$;

create or replace function api_logout(p_token text)
returns void language plpgsql volatile security definer set search_path = public as $$
declare
    v_id char(10);
begin
    if p_token is null or p_token !~ '^[0-9a-f]{64}$' then return; end if;
    update sesiones set estado_ses = 'CER'
     where ses_token_hash = fn_api_hash(p_token) and estado_ses = 'ACT'
    returning id_usuario into v_id;
    if v_id is not null then
        perform sp_logout(v_id, fn_api_ip());
    end if;
end;
$$;

-- Perfil del usuario en sesión (se permite aunque deba cambiar la clave).
create or replace function api_sesion(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr char(10);
    e record;
begin
    v_usr := fn_api_autenticar(p_token, true);
    return fn_usuario_perfil(v_usr);
exception when others then
    get stacked diagnostics e.estado = returned_sqlstate;
    raise;
end;
$$;

create or replace function api_cambiar_clave(p_token text, p_actual text, p_nueva text)
returns void language plpgsql volatile security definer set search_path = public, extensions as $$
declare
    v_usr char(10);
    v_hash varchar;
begin
    v_usr := fn_api_autenticar(p_token, true);
    select usr_passwordhash into v_hash from usuarios where id_usuario = v_usr;
    if v_hash is null or extensions.crypt(coalesce(left(p_actual, 72), ''), v_hash) <> v_hash then
        perform fn_api_falla('La clave actual no es correcta.', 'clave_actual');
    end if;
    perform fn_api_validar_clave(p_nueva, 'clave_nueva');
    if p_nueva = p_actual then
        perform fn_api_falla('La nueva clave debe ser distinta de la actual.', 'clave_nueva');
    end if;
    perform sp_cambiar_clave(v_usr, p_actual, p_nueva);
    -- Por seguridad se cierran las demás sesiones abiertas del usuario.
    update sesiones set estado_ses = 'CER'
     where id_usuario = v_usr and estado_ses = 'ACT' and ses_token_hash <> fn_api_hash(p_token);
end;
$$;

/* ----------------------------- ESQUEMA ---------------------------------
   Describe las tablas que el usuario puede ver: columnas con tipo, largo,
   obligatoriedad, valores permitidos, claves foráneas y permisos. El ERP
   arma sus formularios con esto, así quedan alineados con la base.
   ------------------------------------------------------------------------- */
create or replace function api_esquema(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr char(10);
    v_t text;
    v_rec jsonb;
    v_res jsonb := '{}'::jsonb;
    v_cols jsonb;
    v_fks jsonb;
    v_acc jsonb;
begin
    v_usr := fn_api_autenticar(p_token);
    for v_t, v_rec in select key, value from jsonb_each(fn_api_recursos()) loop
        continue when not fn_usuario_tiene_permiso(v_usr, v_rec ->> 'm', coalesce(v_rec ->> 'v', 'VER'));
        v_fks := fn_api_fks(v_t);

        select jsonb_agg(jsonb_build_object(
                   'n', a.attname,
                   'tipo', t.typname,
                   'largo', case when t.typname in ('varchar', 'bpchar') and a.atttypmod > 4 then a.atttypmod - 4 end,
                   'precision', case when t.typname = 'numeric' and a.atttypmod > 4 then ((a.atttypmod - 4) >> 16) & 65535 end,
                   'escala', case when t.typname = 'numeric' and a.atttypmod > 4 then (a.atttypmod - 4) & 65535 end,
                   'obligatorio', a.attnotnull,
                   'por_defecto', a.atthasdef,
                   'pk', a.attnum = any (pk.indkey::int2[]),
                   'fk', v_fks -> a.attname::text,
                   'reglas', (select jsonb_agg(pg_get_constraintdef(c.oid)) from pg_constraint c
                              where c.conrelid = a.attrelid and c.contype = 'c' and c.conkey = array[a.attnum]),
                   'ro', fn_api_es_ro(v_rec, a.attname::text)
               ) order by a.attnum)
          into v_cols
          from pg_attribute a
          join pg_type t on t.oid = a.atttypid
          left join pg_index pk on pk.indrelid = a.attrelid and pk.indisprimary
         where a.attrelid = ('public.' || v_t)::regclass and a.attnum > 0 and not a.attisdropped
           and not coalesce(v_rec -> 'oc' ? a.attname::text, false);

        select coalesce(jsonb_agg(key), '[]'::jsonb) into v_acc
          from jsonb_each(fn_api_acciones())
         where value ->> 't' = v_t and fn_usuario_tiene_permiso(v_usr, value ->> 'm', value ->> 'a');

        v_res := v_res || jsonb_build_object(v_t, jsonb_build_object(
            'modulo', v_rec ->> 'm',
            'puede_escribir', fn_usuario_tiene_permiso(v_usr, v_rec ->> 'm', v_rec ->> 'e'),
            'crear', coalesce((v_rec ->> 'c')::boolean, false),
            'editar', coalesce((v_rec ->> 'u')::boolean, false),
            'eliminar', v_rec ->> 'd',
            'condicion', v_rec -> 'cond',
            'padre', v_rec -> 'padre',
            'etiqueta', v_rec -> 'et',
            'fecha', v_rec ->> 'f',
            'orden', v_rec ->> 'o',
            'pk', to_jsonb(fn_api_pk(v_t)),
            'columnas', v_cols,
            'acciones', v_acc));
    end loop;
    return v_res;
end;
$$;

/* ----------------------------- LISTAR ----------------------------------
   p_opciones: {buscar, filtros:{col: valor|[valores]|null}, desde, hasta,
                orden, dir, pagina, limite}
   Devuelve {filas, total, etiquetas:{col:{id: texto}}}
   ------------------------------------------------------------------------- */
create or replace function api_listar(p_token text, p_tabla text, p_opciones jsonb default '{}')
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr    char(10);
    v_rec    jsonb;
    v_cols   text[];
    v_where  text := 'true';
    v_buscar text;
    v_k      text;
    v_v      jsonb;
    v_orden  text;
    v_dir    text;
    v_lim    int;
    v_pag    int;
    v_total  bigint;
    v_filas  jsonb;
    v_fks    jsonb;
    v_etq    jsonb := '{}'::jsonb;
    v_mapa   jsonb;
    v_texto  text[];
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    v_rec := fn_api_rec(p_tabla);
    perform fn_api_exigir(v_usr, v_rec ->> 'm', coalesce(v_rec ->> 'v', 'VER'));
    p_opciones := coalesce(p_opciones, '{}'::jsonb);
    v_cols := fn_api_cols_visibles(p_tabla);

    -- Búsqueda libre en columnas de texto
    v_buscar := left(trim(p_opciones ->> 'buscar'), 60);
    if coalesce(v_buscar, '') <> '' then
        v_buscar := '%' || replace(replace(replace(v_buscar, '\', '\\'), '%', '\%'), '_', '\_') || '%';
        select array_agg(a.attname::text) into v_texto
          from pg_attribute a join pg_type t on t.oid = a.atttypid
         where a.attrelid = ('public.' || p_tabla)::regclass and a.attnum > 0 and not a.attisdropped
           and t.typname in ('varchar', 'bpchar', 'text') and a.attname::text = any (v_cols);
        if v_texto is not null then
            v_where := v_where || ' and (' ||
                (select string_agg(format('t.%I::text ilike %L', c, v_buscar), ' or ') from unnest(v_texto) c) || ')';
        end if;
    end if;

    -- Filtros exactos (solo columnas reales y visibles)
    if jsonb_typeof(p_opciones -> 'filtros') = 'object' then
        for v_k, v_v in select key, value from jsonb_each(p_opciones -> 'filtros') loop
            if not v_k = any (v_cols) then
                perform fn_api_falla('Filtro no válido.', v_k);
            end if;
            if jsonb_typeof(v_v) = 'null' then
                v_where := v_where || format(' and t.%I is null', v_k);
            elsif jsonb_typeof(v_v) = 'array' then
                v_where := v_where || format(' and t.%I::text = any (%L::text[])', v_k,
                    (select array_agg(left(x, 60)) from jsonb_array_elements_text(v_v) x));
            else
                v_where := v_where || format(' and t.%I::text = %L', v_k, left(v_v #>> '{}', 60));
            end if;
        end loop;
    end if;

    -- Rango de fechas
    if v_rec ->> 'f' is not null then
        if p_opciones ->> 'desde' ~ '^\d{4}-\d{2}-\d{2}$' then
            v_where := v_where || format(' and t.%I >= %L::date', v_rec ->> 'f', p_opciones ->> 'desde');
        end if;
        if p_opciones ->> 'hasta' ~ '^\d{4}-\d{2}-\d{2}$' then
            v_where := v_where || format(' and t.%I < (%L::date + 1)', v_rec ->> 'f', p_opciones ->> 'hasta');
        end if;
    end if;

    -- Orden
    if p_opciones ->> 'orden' = any (v_cols) then
        v_orden := p_opciones ->> 'orden';
        v_dir := case when lower(p_opciones ->> 'dir') = 'desc' then 'desc' else 'asc' end;
    else
        v_orden := split_part(coalesce(v_rec ->> 'o', (fn_api_pk(p_tabla))[1]), ' ', 1);
        v_dir := case when v_rec ->> 'o' like '% desc' then 'desc' else 'asc' end;
    end if;

    v_lim := least(greatest(coalesce((p_opciones ->> 'limite')::int, 25), 1), 100);
    v_pag := least(greatest(coalesce((p_opciones ->> 'pagina')::int, 1), 1), 100000);

    execute format('select count(*) from %I t where %s', p_tabla, v_where) into v_total;
    execute format(
        'select coalesce(jsonb_agg(to_jsonb(x)), ''[]''::jsonb) from (select %s from %I t where %s order by t.%I %s nulls last, %s limit %s offset %s) x',
        (select string_agg(format('t.%I', c), ', ') from unnest(v_cols) c),
        p_tabla, v_where, v_orden, v_dir,
        (select string_agg(format('t.%I', c), ', ') from unnest(fn_api_pk(p_tabla)) c),
        v_lim, (v_pag - 1) * v_lim)
    into v_filas;

    -- Etiquetas de las claves foráneas presentes en la página
    v_fks := fn_api_fks(p_tabla);
    for v_k in select jsonb_object_keys(v_fks) loop
        continue when not v_k = any (v_cols);
        execute format(
            'select coalesce(jsonb_object_agg(trim(t.%I::text), %s), ''{}''::jsonb) from %I t where t.%I::text = any (select distinct trim(f ->> %L) from jsonb_array_elements($1) f)',
            v_fks -> v_k ->> 'c', fn_api_expr_etiqueta(v_fks -> v_k ->> 't'), v_fks -> v_k ->> 't', v_fks -> v_k ->> 'c', v_k)
        into v_mapa using v_filas;
        v_etq := v_etq || jsonb_build_object(v_k, v_mapa);
    end loop;

    return jsonb_build_object('filas', v_filas, 'total', v_total, 'pagina', v_pag, 'limite', v_lim, 'etiquetas', v_etq);
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- OBTENER --------------------------------- */
create or replace function api_obtener(p_token text, p_tabla text, p_pk jsonb)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr  char(10);
    v_rec  jsonb;
    v_fila jsonb;
    v_fks  jsonb;
    v_k    text;
    v_etq  jsonb := '{}'::jsonb;
    v_txt  text;
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    v_rec := fn_api_rec(p_tabla);
    perform fn_api_exigir(v_usr, v_rec ->> 'm', coalesce(v_rec ->> 'v', 'VER'));
    execute format('select to_jsonb(x) from (select %s from %I t where %s) x',
        (select string_agg(format('t.%I', c), ', ') from unnest(fn_api_cols_visibles(p_tabla)) c),
        p_tabla, fn_api_where_pk(p_tabla, p_pk))
    into v_fila;
    if v_fila is null then
        perform fn_api_falla('El registro no existe o fue eliminado.', 'NO_EXISTE');
    end if;
    v_fks := fn_api_fks(p_tabla);
    for v_k in select jsonb_object_keys(v_fks) loop
        continue when v_fila ->> v_k is null;
        execute format('select %s from %I t where t.%I::text = %L',
            fn_api_expr_etiqueta(v_fks -> v_k ->> 't'), v_fks -> v_k ->> 't', v_fks -> v_k ->> 'c', trim(v_fila ->> v_k))
        into v_txt;
        v_etq := v_etq || jsonb_build_object(v_k, jsonb_build_object(trim(v_fila ->> v_k), v_txt));
    end loop;
    if p_tabla = 'log_auditoria' then
        perform fn_registrar_log('LOG_AUDITORIA', 'SELECT', null, p_pk);
    end if;
    return jsonb_build_object('fila', v_fila, 'etiquetas', v_etq);
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- OPCIONES --------------------------------
   Para las listas desplegables: [{v: id, t: etiqueta, e: estado}]
   Solo registros activos (salvo p_inactivos), máximo 200.
   ------------------------------------------------------------------------- */
create or replace function api_opciones(p_token text, p_tabla text, p_buscar text default null,
                                        p_filtros jsonb default '{}', p_inactivos boolean default false)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr    char(10);
    v_pk     text[];
    v_expr   text;
    v_estado text;
    v_where  text := 'true';
    v_k      text;
    v_res    jsonb;
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    perform fn_api_rec(p_tabla);
    v_expr := fn_api_expr_etiqueta(p_tabla);
    v_pk := fn_api_pk(p_tabla);
    if v_expr is null or array_length(v_pk, 1) <> 1 then
        perform fn_api_falla('Esta tabla no ofrece una lista de opciones.', 'RECURSO');
    end if;
    select c into v_estado from unnest(fn_api_cols(p_tabla)) c where c like 'estado\_%' limit 1;
    if v_estado is not null and not coalesce(p_inactivos, false) then
        v_where := v_where || format(' and t.%I in (''ACT'', ''ABI'', ''PEN'', ''APR'', ''CNF'')', v_estado);
    end if;
    if coalesce(trim(p_buscar), '') <> '' then
        v_where := v_where || format(' and (%s) ilike %L', v_expr,
            '%' || replace(replace(replace(left(trim(p_buscar), 60), '\', '\\'), '%', '\%'), '_', '\_') || '%');
    end if;
    if jsonb_typeof(p_filtros) = 'object' then
        for v_k in select jsonb_object_keys(p_filtros) loop
            if not v_k = any (fn_api_cols_visibles(p_tabla)) then
                perform fn_api_falla('Filtro no válido.', v_k);
            end if;
            v_where := v_where || format(' and t.%I::text = %L', v_k, left(p_filtros ->> v_k, 60));
        end loop;
    end if;
    execute format(
        'select coalesce(jsonb_agg(jsonb_build_object(''v'', trim(x.v), ''t'', x.t, ''e'', x.e) order by x.t), ''[]''::jsonb)
           from (select t.%I::text as v, %s as t, %s as e from %I t where %s order by 2 limit 200) x',
        v_pk[1], v_expr, coalesce(format('t.%I::text', v_estado), 'null'), p_tabla, v_where)
    into v_res;
    return v_res;
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- GUARDAR ---------------------------------
   p_pk null -> crea; p_pk {col: valor} -> edita.
   Solo se escriben las columnas permitidas; los tipos los valida PostgreSQL.
   Devuelve la clave primaria del registro guardado.
   ------------------------------------------------------------------------- */
create or replace function api_guardar(p_token text, p_tabla text, p_datos jsonb, p_pk jsonb default null)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr    char(10);
    v_rec    jsonb;
    v_datos  jsonb;
    v_cols   text[];
    v_pkcols text[];
    v_permit text[];
    v_actual jsonb;
    v_res    jsonb;
    v_k      text;
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    v_rec := fn_api_rec(p_tabla);
    perform fn_api_exigir(v_usr, v_rec ->> 'm', v_rec ->> 'e');
    if jsonb_typeof(p_datos) is distinct from 'object' then
        perform fn_api_falla('No se recibieron datos para guardar.', null);
    end if;
    if length(p_datos::text) > 20000 then
        perform fn_api_falla('Los datos enviados son demasiado grandes.', null);
    end if;

    v_datos := fn_api_limpiar(p_datos);
    v_cols := fn_api_cols(p_tabla);
    v_pkcols := fn_api_pk(p_tabla);

    -- Ninguna columna desconocida ni de solo lectura
    for v_k in select jsonb_object_keys(v_datos) loop
        if not v_k = any (v_cols) then
            perform fn_api_falla('Se recibió un campo que no existe.', v_k);
        end if;
    end loop;

    if p_pk is null then
        ------------------------------- CREAR -------------------------------
        if not coalesce((v_rec ->> 'c')::boolean, false) then
            perform fn_api_falla('En esta sección los registros se crean desde su proceso, no manualmente.', null);
        end if;
        select array_agg(k) into v_permit
          from jsonb_object_keys(v_datos) k
         where not fn_api_es_ro(v_rec, k)
           -- PK autogenerado: no se acepta del cliente
           and not (k = any (v_pkcols) and exists (
                select 1 from pg_attribute a where a.attrelid = ('public.' || p_tabla)::regclass
                and a.attname = k and a.atthasdef));
        if v_permit is null then
            perform fn_api_falla('No se recibieron datos para guardar.', null);
        end if;
        perform fn_api_revisar_padre(v_rec, v_datos);
        perform fn_api_proteger(p_tabla, v_usr, '{}'::jsonb, v_datos);
        execute format('insert into %I as t (%s) select %s from jsonb_populate_record(null::%I, $1) r returning jsonb_build_object(%s)',
            p_tabla,
            (select string_agg(format('%I', c), ', ') from unnest(v_permit) c),
            (select string_agg(format('r.%I', c), ', ') from unnest(v_permit) c),
            p_tabla,
            (select string_agg(format('%L, trim(t.%I::text)', c, c), ', ') from unnest(v_pkcols) c))
        using v_datos into v_res;
    else
        ------------------------------- EDITAR ------------------------------
        if not coalesce((v_rec ->> 'u')::boolean, false) then
            perform fn_api_falla('Los registros de esta sección no se editan manualmente.', null);
        end if;
        execute format('select to_jsonb(t) from %I t where %s for update', p_tabla, fn_api_where_pk(p_tabla, p_pk))
        into v_actual;
        if v_actual is null then
            perform fn_api_falla('El registro no existe o fue eliminado.', 'NO_EXISTE');
        end if;
        if v_rec -> 'cond' is not null and not (v_rec -> 'cond' -> 'val') ? (v_actual ->> (v_rec -> 'cond' ->> 'col')) then
            perform fn_api_falla(format('El registro está %s: ya no se puede modificar.',
                lower(fn_traducir_estado(v_actual ->> (v_rec -> 'cond' ->> 'col')))), null);
        end if;
        perform fn_api_revisar_padre(v_rec, v_actual);
        -- Solo columnas editables y que realmente cambian (el PK no se edita)
        select array_agg(k) into v_permit
          from jsonb_object_keys(v_datos) k
         where not fn_api_es_ro(v_rec, k) and not k = any (v_pkcols)
           and (v_datos -> k) is distinct from (v_actual -> k);
        perform fn_api_proteger(p_tabla, v_usr, v_actual, v_datos);
        if v_permit is not null then
            execute format('update %I t set %s from jsonb_populate_record(null::%I, $1) r where %s',
                p_tabla,
                (select string_agg(format('%I = r.%I', c, c), ', ') from unnest(v_permit) c),
                p_tabla, fn_api_where_pk(p_tabla, p_pk))
            using v_datos;
        end if;
        select jsonb_object_agg(c, trim(v_actual ->> c)) into v_res from unnest(v_pkcols) c;
    end if;
    return v_res;
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- ELIMINAR --------------------------------
   'est': se inactiva (no se borra nada). 'fis': se borra (líneas y tablas
   de configuración sin estado; la bitácora guarda el valor anterior).
   ------------------------------------------------------------------------- */
create or replace function api_eliminar(p_token text, p_tabla text, p_pk jsonb)
returns text language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr    char(10);
    v_rec    jsonb;
    v_actual jsonb;
    v_estado text;
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    v_rec := fn_api_rec(p_tabla);
    perform fn_api_exigir(v_usr, v_rec ->> 'm', v_rec ->> 'e');
    if v_rec ->> 'd' is null then
        perform fn_api_falla('Los registros de esta sección no se eliminan: se anulan desde su proceso.', null);
    end if;
    execute format('select to_jsonb(t) from %I t where %s for update', p_tabla, fn_api_where_pk(p_tabla, p_pk))
    into v_actual;
    if v_actual is null then
        perform fn_api_falla('El registro no existe o ya fue eliminado.', 'NO_EXISTE');
    end if;

    if v_rec ->> 'd' = 'est' then
        select c into v_estado from unnest(fn_api_cols(p_tabla)) c where c like 'estado\_%' limit 1;
        perform fn_api_proteger(p_tabla, v_usr, v_actual, jsonb_build_object(v_estado, 'INA'));
        execute format('update %I t set %I = ''INA'' where %s', p_tabla, v_estado, fn_api_where_pk(p_tabla, p_pk));
        if p_tabla = 'usuarios' then
            update sesiones set estado_ses = 'CER' where id_usuario = v_actual ->> 'id_usuario' and estado_ses = 'ACT';
        end if;
        return 'inactivado';
    end if;

    perform fn_api_revisar_padre(v_rec, v_actual);
    execute format('delete from %I t where %s', p_tabla, fn_api_where_pk(p_tabla, p_pk));
    return 'eliminado';
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- ACCIONES --------------------------------
   Procesos de negocio: usan los procedimientos sp_* existentes, que validan
   estados y disparan inventario, contabilidad, comandas, etc.
   ------------------------------------------------------------------------- */
create or replace function api_accion(p_token text, p_accion text, p_parametros jsonb default '{}')
returns jsonb language plpgsql volatile security definer set search_path = public, extensions as $$
declare
    v_usr  char(10);
    v_def  jsonb := fn_api_acciones() -> p_accion;
    p      jsonb := fn_api_limpiar(p_parametros);
    v_id   text;
    v_txt  text;
    v_num  int;
    e_estado text; e_msg text; e_res text; e_col text; e_pista text;
begin
    v_usr := fn_api_autenticar(p_token);
    if v_def is null then
        perform fn_api_falla('La acción solicitada no existe.', 'RECURSO');
    end if;
    perform fn_api_exigir(v_usr, v_def ->> 'm', v_def ->> 'a');

    case p_accion
    -- COMPRAS -----------------------------------------------------------
    when 'compra_crear' then
        v_id := sp_compra_crear(p ->> 'id_proveedor', (p ->> 'oc_fechaentrega')::timestamptz, v_usr);
        return jsonb_build_object('id', v_id, 'mensaje', 'Orden de compra creada. Agrega los insumos.');
    when 'compra_agregar_insumo' then
        if (p ->> 'ixo_cantidad')::numeric <= 0 then perform fn_api_falla('La cantidad debe ser mayor a cero.', 'ixo_cantidad'); end if;
        if (p ->> 'ixo_valor')::numeric < 0 then perform fn_api_falla('El valor no puede ser negativo.', 'ixo_valor'); end if;
        perform sp_compra_agregar_insumo(p ->> 'id_compra', p ->> 'id_insumo', (p ->> 'ixo_cantidad')::numeric,
                                         (p ->> 'ixo_valor')::numeric, p ->> 'id_um_compra', v_usr);
        return jsonb_build_object('mensaje', 'Insumo agregado a la orden.');
    when 'compra_aprobar' then
        perform sp_compra_aprobar(p ->> 'id_compra', v_usr);
        return jsonb_build_object('mensaje', 'Orden aprobada. Se generó la recepción para bodega y el asiento contable.');
    when 'compra_anular' then
        perform sp_compra_anular(p ->> 'id_compra', v_usr);
        return jsonb_build_object('mensaje', 'Orden de compra anulada.');
    -- RECEPCIONES ------------------------------------------------------
    when 'recepcion_registrar_linea' then
        perform sp_recepcion_registrar_linea(p ->> 'id_recibo', p ->> 'id_insumo', (p ->> 'ixr_qty_recibida')::numeric,
            p ->> 'ixr_lote_proveedor', (p ->> 'ixr_fecha_caducidad')::date, p ->> 'ixr_motivo', v_usr);
        return jsonb_build_object('mensaje', 'Cantidad recibida registrada.');
    when 'recepcion_recibir' then
        perform sp_recepcion_recibir(p ->> 'id_recibo', v_usr);
        return jsonb_build_object('mensaje', 'Recepción confirmada: los insumos ingresaron a bodega.');
    when 'recepcion_cancelar' then
        perform sp_recepcion_cancelar(p ->> 'id_recibo', v_usr);
        return jsonb_build_object('mensaje', 'Recepción cancelada.');
    -- INVENTARIO ---------------------------------------------------------
    when 'inventario_inicial' then
        if (p ->> 'lot_fecha_caducidad')::date < fn_hoy() then
            perform fn_api_falla('La fecha de caducidad no puede estar en el pasado.', 'lot_fecha_caducidad');
        end if;
        v_id := sp_inventario_inicial(p ->> 'id_insumo', (p ->> 'lot_qty_inicial')::numeric,
                                      (p ->> 'lot_costo_unitario')::numeric, (p ->> 'lot_fecha_caducidad')::date, v_usr);
        return jsonb_build_object('id', v_id, 'mensaje', 'Lote de inventario inicial registrado.');
    when 'ajuste_agregar_lote' then
        perform sp_ajuste_agregar_lote(p ->> 'id_ajuste', p ->> 'id_lote', (p ->> 'ixa_cantidad')::numeric,
                                       p ->> 'ixa_tipo_motivo', p ->> 'ixa_observacion', v_usr);
        return jsonb_build_object('mensaje', 'Lote agregado al ajuste.');
    when 'ajuste_aprobar' then
        perform sp_ajuste_aprobar(p ->> 'id_ajuste', v_usr);
        return jsonb_build_object('mensaje', 'Ajuste aprobado: el inventario fue actualizado.');
    when 'ajuste_anular' then
        perform sp_ajuste_anular(p ->> 'id_ajuste', v_usr);
        return jsonb_build_object('mensaje', 'Ajuste anulado.');
    when 'produccion_crear' then
        v_id := sp_produccion_crear(p ->> 'id_insumo', (p ->> 'prd_cantidad')::numeric, p ->> 'id_empleado',
                                    (p ->> 'prd_fecha_caducidad')::date, p ->> 'prd_observacion', v_usr);
        return jsonb_build_object('id', v_id, 'mensaje', 'Producción registrada. Apruébala para mover el inventario.');
    when 'produccion_aprobar' then
        perform sp_produccion_aprobar(p ->> 'id_produccion', v_usr);
        return jsonb_build_object('mensaje', 'Producción aprobada: se descontaron los ingredientes y se creó el lote.');
    when 'produccion_anular' then
        perform sp_produccion_anular(p ->> 'id_produccion', v_usr);
        return jsonb_build_object('mensaje', 'Producción anulada.');
    -- VENTAS -------------------------------------------------------------
    when 'factura_crear' then
        v_id := sp_factura_crear(coalesce(p ->> 'id_empleado', (select id_empleado from usuarios where id_usuario = v_usr)),
                                 p ->> 'id_cliente', coalesce(p ->> 'fac_formapago', 'EFECTIVO'), p ->> 'fac_descripcion', 0, v_usr);
        return jsonb_build_object('id', v_id, 'mensaje', 'Cuenta abierta. Agrega los productos y envíalos a cocina/barra.');
    when 'factura_agregar_producto' then
        if coalesce((p ->> 'pxf_cantidad')::int, 0) not between 1 and 99 then
            perform fn_api_falla('La cantidad debe estar entre 1 y 99.', 'pxf_cantidad');
        end if;
        v_num := sp_factura_agregar_producto(p ->> 'id_factura', p ->> 'id_producto', (p ->> 'pxf_cantidad')::int,
            coalesce((select array_agg(x)::char(10)[] from jsonb_array_elements_text(p -> 'modificadores') x), '{}'),
            p ->> 'pxf_observacion', v_usr);
        return jsonb_build_object('id', v_num, 'mensaje', 'Producto agregado.');
    when 'factura_descuento' then
        if (p ->> 'valor')::numeric < 0 or (coalesce((p ->> 'es_porcentaje')::boolean, false) and (p ->> 'valor')::numeric > 100) then
            perform fn_api_falla('El descuento no es válido.', 'valor');
        end if;
        perform sp_factura_descuento(p ->> 'id_factura', (p ->> 'valor')::numeric, coalesce((p ->> 'es_porcentaje')::boolean, false), v_usr);
        return jsonb_build_object('mensaje', 'Descuento aplicado.');
    when 'factura_enviar' then
        v_num := sp_factura_enviar(p ->> 'id_factura', v_usr);
        return jsonb_build_object('mensaje', 'Enviado a cocina/barra: se crearon las comandas y se descontó el inventario.');
    when 'factura_aprobar' then
        perform sp_factura_cobrar(p ->> 'id_factura', nullif(p ->> 'id_cliente', ''), nullif(p ->> 'fac_formapago', ''), v_usr);
        return jsonb_build_object('mensaje', 'Cuenta cobrada: factura aprobada y asiento contable creado.');
    when 'factura_anular' then
        perform sp_factura_anular(p ->> 'id_factura', v_usr);
        return jsonb_build_object('mensaje', 'Cuenta anulada.');
    -- COMANDAS -------------------------------------------------------------
    when 'comanda_preparar' then
        perform sp_comanda_cambiar_estado(p ->> 'id_comanda', 'PRE', v_usr);
        return jsonb_build_object('mensaje', 'Comanda en preparación.');
    when 'comanda_entregar' then
        perform sp_comanda_cambiar_estado(p ->> 'id_comanda', 'ENT', v_usr);
        return jsonb_build_object('mensaje', 'Comanda entregada.');
    when 'comanda_cancelar' then
        perform sp_comanda_cambiar_estado(p ->> 'id_comanda', 'CAN', v_usr);
        return jsonb_build_object('mensaje', 'Comanda cancelada.');
    -- RESERVAS -------------------------------------------------------------
    when 'reserva_crear' then
        if coalesce(p ->> 'res_origen', 'TEL') not in ('TEL', 'LOC') then
            perform fn_api_falla('Elige si la reserva llegó por teléfono o en el local.', 'res_origen');
        end if;
        v_id := sp_reserva_crear(p ->> 'res_nombre_contacto', p ->> 'res_telefono', (p ->> 'res_fecha')::date,
                                 (p ->> 'res_hora')::time, (p ->> 'res_num_personas')::int, p ->> 'res_ocasion',
                                 p ->> 'res_observaciones', p ->> 'res_mail', coalesce(p ->> 'res_origen', 'TEL'), p ->> 'id_cliente');
        return jsonb_build_object('id', v_id, 'mensaje', 'Reserva registrada.');
    when 'reserva_confirmar' then
        perform sp_reserva_confirmar(p ->> 'id_reserva', (select id_empleado from usuarios where id_usuario = v_usr), v_usr);
        return jsonb_build_object('mensaje', 'Reserva confirmada.');
    when 'reserva_cancelar' then
        if coalesce(length(p ->> 'motivo'), 0) < 3 then
            perform fn_api_falla('Indica el motivo de la cancelación.', 'motivo');
        end if;
        perform sp_reserva_cancelar(p ->> 'id_reserva', left(p ->> 'motivo', 150), v_usr);
        return jsonb_build_object('mensaje', 'Reserva cancelada.');
    when 'reserva_asistio' then
        perform sp_reserva_registrar_asistencia(p ->> 'id_reserva', true, v_usr);
        return jsonb_build_object('mensaje', 'Asistencia registrada.');
    when 'reserva_no_asistio' then
        perform sp_reserva_registrar_asistencia(p ->> 'id_reserva', false, v_usr);
        return jsonb_build_object('mensaje', 'Se registró que el cliente no asistió.');
    -- TALENTO HUMANO -----------------------------------------------------
    when 'pago_generar_nomina' then
        v_num := sp_pago_generar_nomina(p ->> 'id_pago', v_usr);
        return jsonb_build_object('mensaje', format('Nómina generada: %s empleado(s) incluidos.', v_num));
    when 'pago_agregar_bonificacion' then
        perform sp_pago_agregar_bonificacion(p ->> 'id_pago', p ->> 'id_empleado', p ->> 'id_bonificacion',
                                             (p ->> 'bxe_valor')::numeric, (p ->> 'bxe_fecha')::date, v_usr);
        return jsonb_build_object('mensaje', 'Bonificación agregada.');
    when 'pago_agregar_descuento' then
        perform sp_pago_agregar_descuento(p ->> 'id_pago', p ->> 'id_empleado', p ->> 'id_descuento',
                                          (p ->> 'dxe_valor')::numeric, (p ->> 'dxe_fecha')::date, v_usr);
        return jsonb_build_object('mensaje', 'Descuento agregado.');
    when 'pago_aprobar' then
        perform sp_pago_aprobar(p ->> 'id_pago', v_usr);
        return jsonb_build_object('mensaje', 'Rol de pagos aprobado.');
    when 'pago_anular' then
        perform sp_pago_anular(p ->> 'id_pago', v_usr);
        return jsonb_build_object('mensaje', 'Rol de pagos anulado.');
    -- CONTABILIDAD -------------------------------------------------------
    when 'asiento_agregar_linea' then
        if coalesce((p ->> 'cxa_debe')::numeric, 0) <= 0 and coalesce((p ->> 'cxa_haber')::numeric, 0) <= 0 then
            perform fn_api_falla('Ingresa un valor en el Debe o en el Haber.', 'cxa_debe');
        end if;
        perform sp_asiento_agregar_linea(p ->> 'id_asiento', p ->> 'id_cuenta', coalesce((p ->> 'cxa_debe')::numeric, 0),
                                         coalesce((p ->> 'cxa_haber')::numeric, 0), p ->> 'id_centrocosto', v_usr);
        return jsonb_build_object('mensaje', 'Línea agregada al asiento.');
    when 'asiento_aprobar' then
        v_txt := sp_asiento_aprobar(p ->> 'id_asiento', v_usr);
        return jsonb_build_object('mensaje', case when v_txt like 'APR%' then 'Asiento aprobado y mayorizado.'
                                                 else 'El asiento no cuadra: quedó en estado Error. ' || split_part(v_txt, ': ', 2) end,
                                  'ok', v_txt like 'APR%');
    when 'asiento_reabrir' then
        perform sp_asiento_reabrir(p ->> 'id_asiento', v_usr);
        return jsonb_build_object('mensaje', 'Asiento reabierto.');
    when 'asiento_anular' then
        perform sp_asiento_anular(p ->> 'id_asiento', v_usr);
        return jsonb_build_object('mensaje', 'Asiento anulado.');
    -- SEGURIDAD -----------------------------------------------------------
    when 'usuario_crear' then
        if coalesce(p ->> 'usr_username', '') !~ '^[a-z0-9._-]{3,30}$' then
            perform fn_api_falla('El usuario debe tener de 3 a 30 caracteres: minúsculas, números, punto, guion.', 'usr_username');
        end if;
        perform fn_api_validar_clave(p ->> 'clave', 'clave');
        if jsonb_typeof(p -> 'roles') <> 'array' or jsonb_array_length(p -> 'roles') = 0 then
            perform fn_api_falla('Elige al menos un rol.', 'roles');
        end if;
        if exists (select 1 from usuarios where id_empleado = p ->> 'id_empleado') then
            perform fn_api_falla('Ese empleado ya tiene un usuario.', 'id_empleado');
        end if;
        v_id := sp_usuario_crear(p ->> 'id_empleado', p ->> 'usr_username', p ->> 'clave',
            (select array_agg(r.rol_nombre) from roles r
              where r.id_rol in (select jsonb_array_elements_text(p -> 'roles'))), v_usr);
        return jsonb_build_object('id', v_id, 'mensaje', 'Usuario creado. Deberá cambiar la clave en su primer ingreso.');
    when 'usuario_restablecer_clave' then
        perform fn_api_validar_clave(p ->> 'clave', 'clave');
        select usr_username into v_txt from usuarios where id_usuario = p ->> 'id_usuario';
        if v_txt is null then perform fn_api_falla('El usuario no existe.', null); end if;
        perform sp_usuario_establecer_clave(v_txt, p ->> 'clave', true, v_usr);
        update sesiones set estado_ses = 'CER' where id_usuario = p ->> 'id_usuario' and estado_ses = 'ACT';
        return jsonb_build_object('mensaje', 'Clave restablecida. El usuario deberá cambiarla al ingresar.');
    when 'usuario_desbloquear' then
        update usuarios set estado_usr = 'ACT', usr_intentosfallidos = 0
         where id_usuario = p ->> 'id_usuario' and estado_usr = 'BLO';
        if not found then perform fn_api_falla('El usuario no está bloqueado.', null); end if;
        return jsonb_build_object('mensaje', 'Usuario desbloqueado.');
    when 'usuario_cerrar_sesiones' then
        update sesiones set estado_ses = 'CER' where id_usuario = p ->> 'id_usuario' and estado_ses = 'ACT';
        get diagnostics v_num = row_count;
        return jsonb_build_object('mensaje', format('Se cerraron %s sesión(es) del usuario.', v_num));
    end case;
exception when others then
    get stacked diagnostics e_estado = returned_sqlstate, e_msg = message_text, e_res = constraint_name, e_col = column_name, e_pista = pg_exception_hint;
    perform fn_api_relanzar(e_estado, e_msg, e_res, e_col, e_pista);
end;
$$;

/* ----------------------------- TABLERO ---------------------------------
   Indicadores del día según los permisos del usuario.
   ------------------------------------------------------------------------- */
create or replace function api_tablero(p_token text)
returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare
    v_usr char(10);
    v_hoy date := fn_hoy();
    v jsonb := '{}'::jsonb;
begin
    v_usr := fn_api_autenticar(p_token);
    if fn_usuario_tiene_permiso(v_usr, 'RESERVAS', 'VER') then
        v := v || jsonb_build_object('reservas_hoy', (select count(*) from reservas where res_fecha = v_hoy and estado_res in ('PEN', 'CNF')),
                                     'reservas_pendientes', (select count(*) from reservas where res_fecha >= v_hoy and estado_res = 'PEN'),
                                     'proximas_reservas', (select coalesce(jsonb_agg(x), '[]') from (
                                         select id_reserva, res_nombre_contacto, res_fecha, res_hora, res_num_personas, estado_res
                                         from reservas where res_fecha >= v_hoy and estado_res in ('PEN', 'CNF')
                                         order by res_fecha, res_hora limit 6) x));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'VENTAS', 'VER') then
        v := v || jsonb_build_object('ventas_hoy', (select coalesce(sum(fac_total), 0) from facturas
                                                     where estado_fac = 'APR' and (fac_fecha at time zone 'America/Guayaquil')::date = v_hoy),
                                     'facturas_abiertas', (select count(*) from facturas where estado_fac = 'ABI'));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'COMANDAS', 'VER') then
        v := v || jsonb_build_object('comandas_pendientes', (select count(*) from comandas where estado_com in ('PEN', 'PRE')));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'INVENTARIO', 'VER') then
        v := v || jsonb_build_object('insumos_bajo_minimo', (select count(*) from insumos where estado_ins = 'ACT' and ins_stock_actual < ins_stock_minimo),
                                     'lotes_por_caducar', (select count(*) from lotes_insumos where estado_lot = 'ACT' and lot_qty_disponible > 0
                                                           and lot_fecha_caducidad between v_hoy and v_hoy + 3));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'COMPRAS', 'VER') then
        v := v || jsonb_build_object('compras_abiertas', (select count(*) from compras where estado_oc = 'ABI'));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'RECEPCIONES', 'VER') then
        v := v || jsonb_build_object('recepciones_pendientes', (select count(*) from recepciones where estado_rec = 'PEN'));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'CONTABILIDAD', 'VER') then
        v := v || jsonb_build_object('asientos_error', (select count(*) from asientos where estado_asi = 'ERR'));
    end if;
    if fn_usuario_tiene_permiso(v_usr, 'SEGURIDAD', 'AUDITAR') then
        v := v || jsonb_build_object('usuarios_bloqueados', (select count(*) from usuarios where estado_usr = 'BLO'),
                                     'ultimos_eventos', (select coalesce(jsonb_agg(x), '[]') from (
                                         select l.id_log, l.log_fechahora, l.log_tablaafectada, l.log_accion, u.usr_username
                                         from log_auditoria l left join usuarios u on u.id_usuario = l.id_usuario
                                         order by l.log_fechahora desc limit 8) x));
    end if;
    return v;
end;
$$;

/* -------------------------------------------------------------------------
   PERMISOS DE EJECUCIÓN
   ------------------------------------------------------------------------- */
do $$
declare
    v_f regprocedure;
begin
    for v_f in
        select p.oid::regprocedure from pg_proc p
        where p.pronamespace = 'public'::regnamespace and (p.proname like 'fn\_api\_%' or p.proname like 'api\_%')
    loop
        execute format('revoke execute on function %s from public', v_f);
        if exists (select 1 from pg_roles where rolname = 'anon') then
            execute format('revoke execute on function %s from anon', v_f);
        end if;
        if exists (select 1 from pg_roles where rolname = 'authenticated') then
            execute format('revoke execute on function %s from authenticated', v_f);
        end if;
    end loop;

    for v_f in
        select p.oid::regprocedure from pg_proc p
        where p.pronamespace = 'public'::regnamespace and p.proname like 'api\_%'
    loop
        if exists (select 1 from pg_roles where rolname = 'anon') then
            execute format('grant execute on function %s to anon', v_f);
        end if;
        if exists (select 1 from pg_roles where rolname = 'authenticated') then
            execute format('grant execute on function %s to authenticated', v_f);
        end if;
    end loop;
end;
$$;
