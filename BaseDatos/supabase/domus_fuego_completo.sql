/* DOMUS FUEGO - SCRIPT COMPLETO PARA EL EDITOR SQL DE SUPABASE (generado: une 01..08) */


/* >>>>>>>>>>>>>>>>>>>> 01_tablas.sql <<<<<<<<<<<<<<<<<<<< */

/* =========================================================================
   DOMUS FUEGO - ERP GASTRONÓMICO
   Script 01: SECUENCIAS, FUNCIONES BASE Y TABLAS (PostgreSQL / Supabase)
   -------------------------------------------------------------------------
   Convenciones:
   - Identificadores en minúscula (PostgreSQL convierte a minúscula lo que no
     va entre comillas). Ej: id_Compra -> id_compra.
   - IDs de negocio CHAR(10) autogenerados: PREFIJO + número con ceros.
     Ej: OC00000001, FAC0000001, INS0000001.
   - Códigos de catálogo cortos se mantienen como códigos (ciudad 'UIO',
     unidad 'GR', tipo de cuenta 'ACT'); el código de cuenta contable es
     VARCHAR(15) porque el plan de cuentas usa '1.1.03.01.01'.
   - No se eliminan registros: se usan los campos ESTADO_*.
   ========================================================================= */

/* -------------------------------------------------------------------------
   EXTENSIONES (Supabase ya trae el esquema "extensions")
   pgcrypto: cifrado de contraseñas con bcrypt para el login del sistema.
   ------------------------------------------------------------------------- */
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

/* -------------------------------------------------------------------------
   SECUENCIAS PARA LOS IDS
   ------------------------------------------------------------------------- */
create sequence if not exists seq_proveedores;
create sequence if not exists seq_compras;
create sequence if not exists seq_recepciones;
create sequence if not exists seq_categorias;
create sequence if not exists seq_insumos;
create sequence if not exists seq_conversiones;
create sequence if not exists seq_lotes;
create sequence if not exists seq_ajustes;
create sequence if not exists seq_producciones;
create sequence if not exists seq_recetas_sub;
create sequence if not exists seq_movimientos;
create sequence if not exists seq_productos;
create sequence if not exists seq_recetas;
create sequence if not exists seq_grupos_mod;
create sequence if not exists seq_modificadores;
create sequence if not exists seq_clientes;
create sequence if not exists seq_facturas;
create sequence if not exists seq_comandas;
create sequence if not exists seq_reservas;
create sequence if not exists seq_departamentos;
create sequence if not exists seq_cargos;
create sequence if not exists seq_empleados;
create sequence if not exists seq_cargas;
create sequence if not exists seq_pagos;
create sequence if not exists seq_bonificaciones;
create sequence if not exists seq_descuentos;
create sequence if not exists seq_bancos;
create sequence if not exists seq_centros_costos;
create sequence if not exists seq_asientos;
create sequence if not exists seq_usuarios;
create sequence if not exists seq_roles;
create sequence if not exists seq_permisos;
create sequence if not exists seq_log;

/* -------------------------------------------------------------------------
   FUNCIONES BASE (se usan como DEFAULT de las tablas)
   ------------------------------------------------------------------------- */

-- Genera un ID de 10 caracteres: prefijo + correlativo con ceros a la izquierda.
create or replace function fn_generar_id(p_prefijo text, p_secuencia text)
returns char(10)
language sql
volatile
set search_path = public
as $$
    select (p_prefijo || lpad(nextval(p_secuencia::regclass)::text, 10 - length(p_prefijo), '0'))::char(10);
$$;

-- Usuario del sistema que ejecuta la operación (para auditoría).
-- 1) La API puede fijarlo por transacción: select set_config('app.id_usuario', 'USR0000001', true);
-- 2) Si no, se busca el usuario vinculado a la sesión de Supabase Auth (auth.uid()).
create or replace function fn_usuario_actual()
returns char(10)
language plpgsql
stable
set search_path = public
as $$
declare
    v_usuario char(10);
begin
    v_usuario := nullif(current_setting('app.id_usuario', true), '');
    if v_usuario is null then
        begin
            select u.id_usuario into v_usuario
            from usuarios u
            where u.auth_uid = auth.uid();
        exception when others then
            v_usuario := null;
        end;
    end if;
    return v_usuario;
end;
$$;

/* =========================================================================
   CATÁLOGOS GENERALES
   ========================================================================= */

create table ciudades (
    id_ciudad        char(3)     primary key,
    ciu_descripcion  varchar(30) not null,
    ciu_provincia    varchar(30),
    ciu_region       varchar(30)
);

create table unidades_medida (
    id_unidad_medida char(3)     primary key,
    um_descripcion   varchar(20) not null,
    um_tipo          varchar(10) not null default 'UNIDAD'
        constraint chk_um_tipo check (um_tipo in ('MASA', 'VOLUMEN', 'UNIDAD', 'EMPAQUE'))
);

-- Categorías del MENÚ (cat_tipo = 'MEN') y de INSUMOS (cat_tipo = 'INS').
create table categorias (
    id_categoria            char(10)     primary key default fn_generar_id('CAT', 'seq_categorias'),
    cat_nombre              varchar(50)  not null,
    cat_tipo                char(3)      not null
        constraint chk_categorias_tipo check (cat_tipo in ('MEN', 'INS')),
    cat_descripcion         varchar(250),
    cat_food_cost_objetivo  numeric(5,4)
        constraint chk_categorias_food_cost check (cat_food_cost_objetivo is null or (cat_food_cost_objetivo > 0 and cat_food_cost_objetivo < 1)),
    cat_orden               int          not null default 0,
    estado_cat              char(3)      not null default 'ACT'
        constraint chk_categorias_estado check (estado_cat in ('ACT', 'INA')),
    constraint uq_categorias_nombre unique (cat_nombre, cat_tipo)
);

-- Parámetros del sistema (tarifa de IVA, cuentas contables de los asientos automáticos, etc.)
create table parametros (
    par_clave        varchar(40)  primary key,
    par_valor        varchar(60)  not null,
    par_descripcion  varchar(150)
);

/* =========================================================================
   MÓDULO: TALENTO HUMANO
   ========================================================================= */

create table departamentos (
    id_departamento  char(10)    primary key default fn_generar_id('DEP', 'seq_departamentos'),
    id_empleado      char(10),   -- responsable (FK agregada al final por la referencia circular)
    dep_nombre       varchar(30) not null unique,
    dep_telefono     varchar(10),
    dep_mail         varchar(60),
    estado_dep       char(3)     not null default 'ACT'
        constraint chk_departamentos_estado check (estado_dep in ('ACT', 'INA'))
);

create table cargos (
    id_cargo         char(10)    primary key default fn_generar_id('CGO', 'seq_cargos'),
    cgo_descripcion  varchar(40) not null unique,
    estado_cgo       char(3)     not null default 'ACT'
        constraint chk_cargos_estado check (estado_cgo in ('ACT', 'INA'))
);

create table empleados (
    id_empleado          char(10)      primary key default fn_generar_id('EMP', 'seq_empleados'),
    id_departamento      char(10)      not null references departamentos (id_departamento),
    emp_cedula           varchar(20)   not null unique,
    emp_apellido1        varchar(30)   not null,
    emp_apellido2        varchar(30),
    emp_nombre1          varchar(30)   not null,
    emp_nombre2          varchar(30),
    emp_sexo             char(1)
        constraint chk_empleados_sexo check (emp_sexo in ('M', 'F', 'H')),
    emp_fechanacimiento  date          not null,
    emp_sueldo           numeric(10,2) not null
        constraint chk_empleados_sueldo check (emp_sueldo >= 0),
    emp_direccion        varchar(80),
    emp_telefono         varchar(10),
    emp_celular          varchar(10),
    emp_fotografia       varchar(255),
    emp_mail             varchar(60),
    user_id              char(10)      default fn_usuario_actual(),
    estado_emp           char(3)       not null default 'ACT'
        constraint chk_empleados_estado check (estado_emp in ('ACT', 'INA'))
);

create table cargosxempleado (
    id_cargo          char(10) not null references cargos (id_cargo),
    id_empleado       char(10) not null references empleados (id_empleado),
    cxe_fecha_inicio  date     not null,
    cxe_fecha_fin     date,
    user_id           char(10) default fn_usuario_actual(),
    estado_cxe        char(3)  not null default 'ACT'
        constraint chk_cxe_estado check (estado_cxe in ('ACT', 'INA')),
    constraint pk_cargosxempleado primary key (id_cargo, id_empleado, cxe_fecha_inicio),
    constraint chk_cxe_fechas check (cxe_fecha_fin is null or cxe_fecha_fin >= cxe_fecha_inicio)
);

create table cargas (
    id_carga             char(10)    primary key default fn_generar_id('CAR', 'seq_cargas'),
    id_empleado          char(10)    not null references empleados (id_empleado),
    car_cedula           varchar(20) not null,
    car_apellido1        varchar(30) not null,
    car_apellido2        varchar(30),
    car_nombre1          varchar(30) not null,
    car_nombre2          varchar(30),
    car_sexo             char(1)
        constraint chk_cargas_sexo check (car_sexo in ('M', 'F', 'H')),
    car_fechanacimiento  date        not null,
    car_parentesco       varchar(20),
    car_estadocivil      varchar(20),
    car_dependencia      varchar(20),
    user_id              char(10)    default fn_usuario_actual(),
    estado_car           char(3)     not null default 'ACT'
        constraint chk_cargas_estado check (estado_car in ('ACT', 'INA'))
);

create table pagos (
    id_pago           char(10)    primary key default fn_generar_id('PAG', 'seq_pagos'),
    pag_descripcion   varchar(40) not null,
    pag_fecha_inicio  date        not null,
    pag_fecha_fin     date        not null,
    user_id           char(10)    default fn_usuario_actual(),
    estado_pag        char(3)     not null default 'ABI'
        constraint chk_pagos_estado check (estado_pag in ('ABI', 'APR', 'ANU')),
    constraint chk_pagos_fechas check (pag_fecha_fin >= pag_fecha_inicio)
);

create table pagxemp (
    id_pago             char(10)      not null references pagos (id_pago),
    id_empleado         char(10)      not null references empleados (id_empleado),
    pxe_sueldo          numeric(10,2) not null default 0,
    pxe_bonificaciones  numeric(10,2) not null default 0,
    pxe_descuentos      numeric(10,2) not null default 0,
    pxe_valor_neto      numeric(10,2) not null default 0,
    estado_pxe          char(3)       not null default 'ABI'
        constraint chk_pxe_estado check (estado_pxe in ('ABI', 'APR', 'ANU')),
    constraint pk_pagxemp primary key (id_pago, id_empleado),
    constraint chk_pagxemp_valores check (pxe_sueldo >= 0 and pxe_bonificaciones >= 0 and pxe_descuentos >= 0 and pxe_valor_neto >= 0)
);

create table bonificaciones (
    id_bonificacion  char(10)      primary key default fn_generar_id('BON', 'seq_bonificaciones'),
    bon_descripcion  varchar(40)   not null unique,
    bon_valor        numeric(10,2) not null default 0
        constraint chk_bonificaciones_valor check (bon_valor >= 0),
    estado_bon       char(3)       not null default 'ACT'
        constraint chk_bonificaciones_estado check (estado_bon in ('ACT', 'INA'))
);

create table bonxempxpag (
    id_pago          char(10)      not null,
    id_empleado      char(10)      not null,
    id_bonificacion  char(10)      not null references bonificaciones (id_bonificacion),
    bxe_fecha        date          not null default current_date,
    bxe_valor        numeric(10,2) not null
        constraint chk_bxe_valor check (bxe_valor > 0),
    estado_bxe       char(3)       not null default 'ABI'
        constraint chk_bxe_estado check (estado_bxe in ('ABI', 'APR', 'ANU')),
    constraint pk_bonxempxpag primary key (id_pago, id_empleado, id_bonificacion, bxe_fecha),
    constraint fk_bxe_pagxemp foreign key (id_pago, id_empleado) references pagxemp (id_pago, id_empleado)
);

create table descuentos (
    id_descuento     char(10)      primary key default fn_generar_id('DES', 'seq_descuentos'),
    des_descripcion  varchar(40)   not null unique,
    des_valor        numeric(10,2) not null default 0
        constraint chk_descuentos_valor check (des_valor >= 0),
    estado_des       char(3)       not null default 'ACT'
        constraint chk_descuentos_estado check (estado_des in ('ACT', 'INA'))
);

create table desxempxpag (
    id_pago       char(10)      not null,
    id_empleado   char(10)      not null,
    id_descuento  char(10)      not null references descuentos (id_descuento),
    dxe_fecha     date          not null default current_date,
    dxe_valor     numeric(10,2) not null
        constraint chk_dxe_valor check (dxe_valor > 0),
    estado_dxe    char(3)       not null default 'ABI'
        constraint chk_dxe_estado check (estado_dxe in ('ABI', 'APR', 'ANU')),
    constraint pk_desxempxpag primary key (id_pago, id_empleado, id_descuento, dxe_fecha),
    constraint fk_dxe_pagxemp foreign key (id_pago, id_empleado) references pagxemp (id_pago, id_empleado)
);

/* =========================================================================
   MÓDULO: SEGURIDAD Y CONTROL DE ACCESO
   ========================================================================= */

create table usuarios (
    id_usuario               char(10)     primary key default fn_generar_id('USR', 'seq_usuarios'),
    id_empleado              char(10)     not null unique references empleados (id_empleado),
    auth_uid                 uuid         unique,  -- vínculo con auth.users de Supabase Auth
    usr_username             varchar(50)  not null unique,
    usr_passwordhash         varchar(255), -- opcional: con Supabase Auth la clave la gestiona Supabase
    usr_intentosfallidos     int          not null default 0
        constraint chk_usuarios_intentos check (usr_intentosfallidos >= 0),
    usr_ultimoacceso         timestamptz,
    usr_requierecambioclave  boolean      not null default true,
    usr_fechacambioclave     timestamptz,
    usr_tokenrecuperacion    varchar(255),
    estado_usr               char(3)      not null default 'ACT'
        constraint chk_usuarios_estado check (estado_usr in ('ACT', 'INA', 'BLO'))
);

create table roles (
    id_rol           char(10)     primary key default fn_generar_id('ROL', 'seq_roles'),
    rol_nombre       varchar(50)  not null unique,
    rol_descripcion  varchar(100),
    estado_rol       char(3)      not null default 'ACT'
        constraint chk_roles_estado check (estado_rol in ('ACT', 'INA'))
);

create table usuariosxroles (
    id_usuario  char(10) not null references usuarios (id_usuario),
    id_rol      char(10) not null references roles (id_rol),
    estado_uxr  char(3)  not null default 'ACT'
        constraint chk_uxr_estado check (estado_uxr in ('ACT', 'INA')),
    constraint pk_usuariosxroles primary key (id_usuario, id_rol)
);

create table permisos (
    id_permiso       char(10)     primary key default fn_generar_id('PRM', 'seq_permisos'),
    prm_modulo       varchar(50)  not null,
    prm_accion       varchar(50)  not null,
    prm_descripcion  varchar(100),
    estado_prm       char(3)      not null default 'ACT'
        constraint chk_permisos_estado check (estado_prm in ('ACT', 'INA')),
    constraint uq_permisos unique (prm_modulo, prm_accion)
);

create table rolesxpermisos (
    id_rol      char(10) not null references roles (id_rol),
    id_permiso  char(10) not null references permisos (id_permiso),
    estado_rxp  char(3)  not null default 'ACT'
        constraint chk_rxp_estado check (estado_rxp in ('ACT', 'INA')),
    constraint pk_rolesxpermisos primary key (id_rol, id_permiso)
);

-- Sin FK a USUARIOS a propósito: un log nunca debe impedir una operación.
create table log_auditoria (
    id_log             char(10)    primary key default fn_generar_id('L', 'seq_log'),
    id_usuario         char(10),
    log_fechahora      timestamptz not null default now(),
    log_tablaafectada  varchar(50) not null,
    log_accion         varchar(20) not null
        constraint chk_log_accion check (log_accion in (
            'INSERT', 'UPDATE', 'DELETE', 'SELECT', 'LOGIN', 'LOGIN_FAIL', 'LOGOUT',
            'UPDATE-ANULAR', 'UPDATE-APROBAR', 'UPDATE-ENTREGAR', 'UPDATE-ERROR', 'UPDATE-RECIBIR')),
    log_ip             varchar(45),
    log_valoranterior  jsonb,
    log_valornuevo     jsonb
);

/* =========================================================================
   MÓDULO: INVENTARIOS (INSUMOS / MATERIA PRIMA)
   ========================================================================= */

create table insumos (
    id_insumo              char(10)      primary key default fn_generar_id('INS', 'seq_insumos'),
    id_categoria           char(10)      references categorias (id_categoria),
    ins_descripcion        varchar(60)   not null unique,
    id_um_base             char(3)       not null references unidades_medida (id_unidad_medida),
    ins_costo_promedio     numeric(10,4) not null default 0
        constraint chk_insumos_costo check (ins_costo_promedio >= 0),
    ins_stock_minimo       numeric(10,2) not null default 0
        constraint chk_insumos_stock_min check (ins_stock_minimo >= 0),
    ins_stock_actual       numeric(10,2) not null default 0
        constraint chk_insumos_stock check (ins_stock_actual >= 0),
    ins_es_perecedero      boolean       not null default false,
    ins_es_subreceta       boolean       not null default false,
    ins_rendimiento_receta numeric(10,2), -- solo sub-recetas: cuánto rinde una tanda de su receta (en UM base)
    ins_dias_vida_util     int,          -- caducidad sugerida en días para lotes producidos/iniciales
    estado_ins             char(3)       not null default 'ACT'
        constraint chk_insumos_estado check (estado_ins in ('ACT', 'INA')),
    constraint chk_insumos_subreceta check (
        (ins_es_subreceta and ins_rendimiento_receta > 0) or (not ins_es_subreceta and ins_rendimiento_receta is null))
);

-- Ej: 1 BOT de tequila = 750 ML; 1 KG de picaña = 1000 GR.
create table conversiones_um (
    id_conversion      char(10)      primary key default fn_generar_id('CNV', 'seq_conversiones'),
    id_insumo          char(10)      not null references insumos (id_insumo),
    id_um_origen       char(3)       not null references unidades_medida (id_unidad_medida),
    id_um_destino      char(3)       not null references unidades_medida (id_unidad_medida),
    factor_conversion  numeric(10,4) not null
        constraint chk_conversiones_factor check (factor_conversion > 0),
    constraint uq_conversiones unique (id_insumo, id_um_origen),
    constraint chk_conversiones_um check (id_um_origen <> id_um_destino)
);

/* =========================================================================
   MÓDULO: COMPRAS
   ========================================================================= */

create table proveedores (
    id_proveedor   char(10)    primary key default fn_generar_id('PRV', 'seq_proveedores'),
    prv_nombre     varchar(60) not null,
    prv_ruc_ced    varchar(13) not null unique,
    prv_telefono   varchar(10),
    prv_mail       varchar(60),
    id_ciudad      char(3)     not null references ciudades (id_ciudad),
    prv_celular    varchar(10),
    prv_direccion  varchar(80),
    estado_prv     char(3)     not null default 'ACT'
        constraint chk_proveedores_estado check (estado_prv in ('ACT', 'INA'))
);

create table compras (
    id_compra        char(10)      primary key default fn_generar_id('OC', 'seq_compras'),
    id_proveedor     char(10)      not null references proveedores (id_proveedor),
    oc_fecha         timestamptz   not null default now(),
    oc_fechaentrega  date,
    oc_subtotal      numeric(10,2) not null default 0,
    oc_iva           numeric(10,2) not null default 0,
    oc_total         numeric(10,2) not null default 0,
    user_id          char(10)      default fn_usuario_actual(),
    estado_oc        char(3)       not null default 'ABI'
        constraint chk_compras_estado check (estado_oc in ('ABI', 'APR', 'ANU')),
    constraint chk_compras_totales check (oc_subtotal >= 0 and oc_iva >= 0 and oc_total >= 0),
    -- La entrega esperada no puede ser antes del día en que se hizo la orden (hora de Ecuador).
    constraint chk_compras_entrega check (oc_fechaentrega is null or oc_fechaentrega >= (oc_fecha at time zone 'America/Guayaquil')::date)
);

-- Insumos que ofrece cada proveedor: la orden de compra solo acepta estos.
create table insxprv (
    id_proveedor  char(10) not null references proveedores (id_proveedor),
    id_insumo     char(10) not null references insumos (id_insumo),
    constraint pk_insxprv primary key (id_proveedor, id_insumo)
);

-- Detalle de la OC: insumos pedidos en su unidad de compra (KG, BOT, CAJ...).
create table insxoc (
    id_compra     char(10)      not null references compras (id_compra),
    id_insumo     char(10)      not null references insumos (id_insumo),
    id_um_compra  char(3)       not null references unidades_medida (id_unidad_medida),
    ixo_cantidad  numeric(10,2) not null
        constraint chk_insxoc_cantidad check (ixo_cantidad > 0),
    ixo_valor     numeric(10,4) not null
        constraint chk_insxoc_valor check (ixo_valor >= 0),
    ixo_subtotal  numeric(10,2) not null default 0,
    estado_ixo    char(3)       not null default 'ABI'
        constraint chk_insxoc_estado check (estado_ixo in ('ABI', 'APR', 'ANU')),
    constraint pk_insxoc primary key (id_compra, id_insumo)
);

create table recepciones (
    id_recibo        char(10)    primary key default fn_generar_id('REC', 'seq_recepciones'),
    id_compra        char(10)    not null references compras (id_compra),
    rec_descripcion  varchar(60),
    rec_fechahora    timestamptz not null default now(),
    rec_num_produc   int         not null default 0,
    user_id          char(10)    default fn_usuario_actual(),
    estado_rec       char(3)     not null default 'PEN'
        constraint chk_recepciones_estado check (estado_rec in ('PEN', 'REC', 'CAN'))
);

-- Detalle de la recepción: Bodega registra lo recibido, el lote del proveedor y la caducidad.
create table insxrec (
    id_recibo            char(10)      not null references recepciones (id_recibo),
    id_insumo            char(10)      not null references insumos (id_insumo),
    id_um_compra         char(3)       not null references unidades_medida (id_unidad_medida),
    ixr_cantidad         numeric(10,2) not null
        constraint chk_insxrec_cantidad check (ixr_cantidad > 0),
    ixr_qty_recibida     numeric(10,2) not null default 0
        constraint chk_insxrec_recibida check (ixr_qty_recibida >= 0),
    ixr_lote_proveedor   varchar(30),
    ixr_fecha_caducidad  date,
    ixr_motivo           varchar(60),
    estado_ixr           char(3)       not null default 'PEN'
        constraint chk_insxrec_estado check (estado_ixr in ('PEN', 'REC', 'CAN')),
    constraint pk_insxrec primary key (id_recibo, id_insumo)
);

/* =========================================================================
   MÓDULO: PRODUCCIÓN INTERNA (SUB-RECETAS: guacamole, pico de gallo, sirope...)
   ========================================================================= */

-- Receta de una sub-receta: ingredientes para UNA tanda (que rinde insumos.ins_rendimiento_receta).
create table recetas_subreceta (
    id_receta_sub        char(10)      primary key default fn_generar_id('RSB', 'seq_recetas_sub'),
    id_subreceta         char(10)      not null references insumos (id_insumo),
    id_insumo            char(10)      not null references insumos (id_insumo),
    rsu_cantidad         numeric(10,2) not null
        constraint chk_rsu_cantidad check (rsu_cantidad > 0),
    rsu_porcentaje_merma numeric(5,2)  not null default 0
        constraint chk_rsu_merma check (rsu_porcentaje_merma >= 0 and rsu_porcentaje_merma < 100),
    rsu_instrucciones    varchar(150),
    constraint uq_recetas_subreceta unique (id_subreceta, id_insumo),
    constraint chk_rsu_distinto check (id_subreceta <> id_insumo)
);

create table producciones (
    id_produccion        char(10)      primary key default fn_generar_id('OP', 'seq_producciones'),
    id_insumo            char(10)      not null references insumos (id_insumo),  -- sub-receta producida
    id_empleado          char(10)      not null references empleados (id_empleado),
    prd_cantidad         numeric(10,2) not null
        constraint chk_producciones_cantidad check (prd_cantidad > 0),
    prd_fechahora        timestamptz   not null default now(),
    prd_fecha_caducidad  date,
    prd_costo_total      numeric(10,2) not null default 0,
    prd_observacion      varchar(150),
    user_id              char(10)      default fn_usuario_actual(),
    estado_prd           char(3)       not null default 'ABI'
        constraint chk_producciones_estado check (estado_prd in ('ABI', 'APR', 'ANU'))
);

/* =========================================================================
   MÓDULO: LOTES (FEFO) Y AJUSTES
   ========================================================================= */

create table lotes_insumos (
    id_lote               char(10)      primary key default fn_generar_id('LOT', 'seq_lotes'),
    id_insumo             char(10)      not null references insumos (id_insumo),
    lot_origen            char(3)       not null default 'REC'
        constraint chk_lotes_origen check (lot_origen in ('REC', 'PRD', 'INI', 'AJU')),
    id_recibo             char(10)      references recepciones (id_recibo),
    id_produccion         char(10)      references producciones (id_produccion),
    lot_codigo_proveedor  varchar(30),
    lot_fecha_ingreso     date          not null default current_date,
    lot_fecha_caducidad   date,
    lot_qty_inicial       numeric(10,2) not null
        constraint chk_lotes_inicial check (lot_qty_inicial > 0),
    lot_qty_disponible    numeric(10,2) not null
        constraint chk_lotes_disponible check (lot_qty_disponible >= 0),
    lot_costo_unitario    numeric(10,4) not null default 0
        constraint chk_lotes_costo check (lot_costo_unitario >= 0),
    estado_lot            char(3)       not null default 'ACT'
        constraint chk_lotes_estado check (estado_lot in ('ACT', 'AGO', 'CAD')),
    constraint uq_lotes_insumo unique (id_lote, id_insumo),
    constraint chk_lotes_trazabilidad check (
        (lot_origen = 'REC' and id_recibo is not null) or
        (lot_origen = 'PRD' and id_produccion is not null) or
        (lot_origen in ('INI', 'AJU')))
);

create table ajustes (
    id_ajuste       char(10)    primary key default fn_generar_id('AJU', 'seq_ajustes'),
    id_empleado     char(10)    not null references empleados (id_empleado),
    aju_descripcion varchar(60) not null,
    aju_fechahora   timestamptz not null default now(),
    aju_num_produc  int         not null default 0,
    user_id         char(10)    default fn_usuario_actual(),
    estado_aju      char(3)     not null default 'ABI'
        constraint chk_ajustes_estado check (estado_aju in ('ABI', 'APR', 'ANU'))
);

-- Detalle del ajuste por LOTE. Cantidad negativa = salida (merma, caducidad, robo); positiva = sobrante de conteo.
create table insxaju (
    id_ajuste         char(10)      not null references ajustes (id_ajuste),
    id_lote           char(10)      not null,
    id_insumo         char(10)      not null,
    ixa_cantidad      numeric(10,2) not null
        constraint chk_insxaju_cantidad check (ixa_cantidad <> 0),
    ixa_qty_ajustada  numeric(10,2),  -- saldo del lote después del ajuste (se llena al aprobar)
    ixa_tipo_motivo   varchar(25)   not null
        constraint chk_insxaju_motivo check (ixa_tipo_motivo in
            ('CADUCIDAD', 'MERMA_COCINA', 'MERMA_PORCIONAMIENTO', 'DAÑO', 'ROBO', 'CONTEO')),
    ixa_observacion   varchar(150),
    estado_ixa        char(3)       not null default 'ABI'
        constraint chk_insxaju_estado check (estado_ixa in ('ABI', 'APR', 'ANU')),
    constraint pk_insxaju primary key (id_ajuste, id_lote),
    constraint fk_insxaju_lote foreign key (id_lote, id_insumo) references lotes_insumos (id_lote, id_insumo),
    constraint chk_insxaju_signo check (ixa_cantidad < 0 or ixa_tipo_motivo = 'CONTEO')
);

-- Kárdex: cada entrada/salida de inventario por lote.
create table movimientos_inventario (
    id_movimiento       char(10)      primary key default fn_generar_id('M', 'seq_movimientos'),
    mov_fechahora       timestamptz   not null default now(),
    id_insumo           char(10)      not null references insumos (id_insumo),
    id_lote             char(10)      not null references lotes_insumos (id_lote),
    mov_tipo            char(3)       not null
        constraint chk_movimientos_tipo check (mov_tipo in ('INI', 'REC', 'VEN', 'AJU', 'PRC', 'PRP')),
    mov_documento       char(10),
    mov_cantidad        numeric(10,2) not null
        constraint chk_movimientos_cantidad check (mov_cantidad <> 0),
    mov_costo_unitario  numeric(10,4) not null default 0,
    user_id             char(10)      default fn_usuario_actual()
);

/* =========================================================================
   MÓDULO: MENÚ (CATÁLOGO DE VENTA), RECETAS Y MODIFICADORES
   ========================================================================= */

create table productos_menu (
    id_producto               char(10)      primary key default fn_generar_id('PRO', 'seq_productos'),
    id_categoria              char(10)      not null references categorias (id_categoria),
    pro_descripcion           varchar(60)   not null,
    pro_detalle               varchar(250),  -- texto para la carta/web: "Filete de pollo, chorizo, ensalada fresca"
    pro_porcion               varchar(20),   -- "250 g", "6 alitas", "Copa"
    pro_costo_receta          numeric(10,4) not null default 0,  -- calculado desde RECETAS
    pro_precio_venta          numeric(10,2) not null
        constraint chk_productos_precio check (pro_precio_venta >= 0),
    pro_requiere_preparacion  boolean       not null default true,
    pro_area_preparacion      char(3)       not null default 'COC'
        constraint chk_productos_area check (pro_area_preparacion in ('COC', 'BAR', 'NIN')),
    pro_imagen_url            varchar(255),
    pro_visible_web           boolean       not null default true,
    pro_orden                 int           not null default 0,
    estado_prod               char(3)       not null default 'ACT'
        constraint chk_productos_estado check (estado_prod in ('ACT', 'INA')),
    constraint uq_productos_descripcion unique (id_categoria, pro_descripcion),
    constraint chk_productos_preparacion check (
        (pro_requiere_preparacion and pro_area_preparacion <> 'NIN') or
        (not pro_requiere_preparacion and pro_area_preparacion = 'NIN'))
);

-- Escandallo: insumos (en UM base) que consume UNA unidad del producto.
create table recetas (
    id_receta             char(10)      primary key default fn_generar_id('RCT', 'seq_recetas'),
    id_producto           char(10)      not null references productos_menu (id_producto),
    id_insumo             char(10)      not null references insumos (id_insumo),
    rec_cantidad          numeric(10,2) not null
        constraint chk_recetas_cantidad check (rec_cantidad > 0),
    rec_porcentaje_merma  numeric(5,2)  not null default 0
        constraint chk_recetas_merma check (rec_porcentaje_merma >= 0 and rec_porcentaje_merma < 100),
    rec_instrucciones     varchar(150),
    constraint uq_recetas unique (id_producto, id_insumo)
);

-- Ej: "Papas a elección" (elegir 1), "Salsa de alitas" (elegir 1), "Término de la carne" (opcional).
create table grupos_modificadores (
    id_grupo           char(10)    primary key default fn_generar_id('GMO', 'seq_grupos_mod'),
    gmo_nombre         varchar(40) not null unique,
    gmo_min_seleccion  int         not null default 0,
    gmo_max_seleccion  int         not null default 1,
    estado_gmo         char(3)     not null default 'ACT'
        constraint chk_gmo_estado check (estado_gmo in ('ACT', 'INA')),
    constraint chk_gmo_seleccion check (gmo_min_seleccion >= 0 and gmo_max_seleccion >= 1 and gmo_max_seleccion >= gmo_min_seleccion)
);

create table modificadores (
    id_modificador    char(10)      primary key default fn_generar_id('MOD', 'seq_modificadores'),
    id_grupo          char(10)      not null references grupos_modificadores (id_grupo),
    mod_nombre        varchar(40)   not null,
    mod_precio_extra  numeric(10,2) not null default 0
        constraint chk_modificadores_precio check (mod_precio_extra >= 0),
    mod_orden         int           not null default 0,
    estado_mod        char(3)       not null default 'ACT'
        constraint chk_modificadores_estado check (estado_mod in ('ACT', 'INA')),
    constraint uq_modificadores unique (id_grupo, mod_nombre)
);

-- Qué grupos de modificadores ofrece cada producto.
create table productosxgrupos (
    id_producto  char(10) not null references productos_menu (id_producto),
    id_grupo     char(10) not null references grupos_modificadores (id_grupo),
    pxg_orden    int      not null default 0,
    constraint pk_productosxgrupos primary key (id_producto, id_grupo)
);

-- Insumos adicionales que consume un modificador (ej. "Fritas" suma aceite).
create table modificadoresxinsumos (
    id_modificador        char(10)      not null references modificadores (id_modificador),
    id_insumo             char(10)      not null references insumos (id_insumo),
    mxi_cantidad          numeric(10,2) not null
        constraint chk_mxi_cantidad check (mxi_cantidad > 0),
    mxi_porcentaje_merma  numeric(5,2)  not null default 0
        constraint chk_mxi_merma check (mxi_porcentaje_merma >= 0 and mxi_porcentaje_merma < 100),
    constraint pk_modificadoresxinsumos primary key (id_modificador, id_insumo)
);

/* =========================================================================
   MÓDULO: VENTAS, COMANDAS Y RESERVAS
   ========================================================================= */

create table clientes (
    id_cliente           char(10)      primary key default fn_generar_id('CLI', 'seq_clientes'),
    cli_nombre           varchar(60)   not null,
    cli_ruc_ced          varchar(13)   not null unique,
    cli_telefono         varchar(10),
    cli_mail             varchar(60),
    id_ciudad            char(3)       not null references ciudades (id_ciudad),
    cli_celular          varchar(10),
    cli_direccion        varchar(80),
    cli_montomaxcredito  numeric(10,2) not null default 0,
    cli_descuento        numeric(5,2)  not null default 0,
    estado_cli           char(3)       not null default 'ACT'
        constraint chk_clientes_estado check (estado_cli in ('ACT', 'INA')),
    constraint chk_clientes_credito_desc check (cli_montomaxcredito >= 0 and cli_descuento >= 0 and cli_descuento <= 100)
);

create table facturas (
    id_factura        char(10)      primary key default fn_generar_id('FAC', 'seq_facturas'),
    id_cliente        char(10)      not null references clientes (id_cliente),
    id_empleado       char(10)      not null references empleados (id_empleado),
    fac_descripcion   varchar(60),
    fac_fecha         timestamptz   not null default now(),
    fac_subtotal      numeric(10,2) not null default 0,
    fac_descuento     numeric(10,2) not null default 0,
    fac_iva           numeric(10,2) not null default 0,
    fac_formapago     varchar(20)   not null default 'EFECTIVO'
        constraint chk_facturas_formapago check (fac_formapago in ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'CREDITO')),
    fac_total         numeric(10,2) not null default 0,
    fac_costo_total   numeric(10,2) not null default 0,  -- costo real FEFO de lo vendido (al aprobar)
    user_id           char(10)      default fn_usuario_actual(),
    estado_fac        char(3)       not null default 'ABI'
        constraint chk_facturas_estado check (estado_fac in ('ABI', 'APR', 'ANU')),
    constraint chk_facturas_totales check (fac_subtotal >= 0 and fac_descuento >= 0 and fac_iva >= 0 and fac_total >= 0),
    constraint chk_facturas_descuento check (fac_descuento <= fac_subtotal)
);

-- Detalle por LÍNEA: el mismo plato puede pedirse dos veces con distintos modificadores.
create table proxfac (
    id_factura       char(10)      not null references facturas (id_factura),
    pxf_linea        smallint      not null,
    id_producto      char(10)      not null references productos_menu (id_producto),
    pxf_cantidad     int           not null
        constraint chk_proxfac_cantidad check (pxf_cantidad > 0),
    pxf_precio       numeric(10,2) not null
        constraint chk_proxfac_precio check (pxf_precio >= 0),  -- precio unitario incluidos extras
    pxf_subtotal     numeric(10,2) not null default 0,
    pxf_observacion  varchar(150),
    pxf_costo        numeric(10,2) not null default 0,
    estado_pxf       char(3)       not null default 'ABI'
        constraint chk_proxfac_estado check (estado_pxf in ('ABI', 'APR', 'ANU')),
    constraint pk_proxfac primary key (id_factura, pxf_linea)
);

create table proxfacxmod (
    id_factura        char(10)      not null,
    pxf_linea         smallint      not null,
    id_modificador    char(10)      not null references modificadores (id_modificador),
    pfm_precio_extra  numeric(10,2) not null default 0,
    constraint pk_proxfacxmod primary key (id_factura, pxf_linea, id_modificador),
    constraint fk_pfm_linea foreign key (id_factura, pxf_linea) references proxfac (id_factura, pxf_linea) on delete cascade
);

-- Comandas (antes ENTREGAS): orden de preparación para Cocina (COC) o Barra (BAR).
-- Una cuenta abierta puede tener varias por área: una por cada ronda enviada.
create table comandas (
    id_comanda          char(10)    primary key default fn_generar_id('COM', 'seq_comandas'),
    id_factura          char(10)    not null references facturas (id_factura),
    com_area            char(3)     not null
        constraint chk_comandas_area check (com_area in ('COC', 'BAR')),
    com_descripcion     varchar(60),
    com_fechahora       timestamptz not null default now(),
    com_fecha_despacho  timestamptz,
    com_num_produc      int         not null default 0,
    user_id             char(10)    default fn_usuario_actual(),
    estado_com          char(3)     not null default 'PEN'
        constraint chk_comandas_estado check (estado_com in ('PEN', 'PRE', 'ENT', 'CAN'))
    -- Sin unique (factura, área): cada envío a cocina/barra crea su propia comanda.
);

create table proxcom (
    id_comanda         char(10)    not null references comandas (id_comanda),
    id_factura         char(10)    not null,
    pxf_linea          smallint    not null,
    id_producto        char(10)    not null references productos_menu (id_producto),
    pxc_cantidad       int         not null
        constraint chk_proxcom_cantidad check (pxc_cantidad > 0),
    pxc_qty_entregada  int         not null default 0
        constraint chk_proxcom_entregada check (pxc_qty_entregada >= 0),
    pxc_motivo         varchar(60),
    estado_pxc         char(3)     not null default 'PEN'
        constraint chk_proxcom_estado check (estado_pxc in ('PEN', 'PRE', 'ENT', 'CAN')),
    constraint pk_proxcom primary key (id_comanda, pxf_linea),
    constraint fk_proxcom_linea foreign key (id_factura, pxf_linea) references proxfac (id_factura, pxf_linea)
);

create table reservas (
    id_reserva           char(10)     primary key default fn_generar_id('RES', 'seq_reservas'),
    id_cliente           char(10)     references clientes (id_cliente),
    res_nombre_contacto  varchar(60)  not null,
    res_telefono         varchar(15)  not null,
    res_mail             varchar(60),
    res_fecha            date         not null,
    res_hora             time         not null,
    res_num_personas     smallint     not null
        constraint chk_reservas_personas check (res_num_personas between 1 and 50),
    res_ocasion          varchar(40),   -- cumpleaños, aniversario, negocios...
    res_observaciones    varchar(250),
    res_origen           char(3)      not null default 'WEB'
        constraint chk_reservas_origen check (res_origen in ('WEB', 'TEL', 'LOC')),
    res_fecha_registro   timestamptz  not null default now(),
    id_empleado          char(10)     references empleados (id_empleado),  -- quién la confirmó
    res_motivo_cancelacion varchar(150),
    user_id              char(10)     default fn_usuario_actual(),
    estado_res           char(3)      not null default 'PEN'
        constraint chk_reservas_estado check (estado_res in ('PEN', 'CNF', 'CAN', 'ASI', 'NAS'))
);

/* =========================================================================
   MÓDULO: CONTABILIDAD
   ========================================================================= */

create table bancos (
    id_banco    char(10)    primary key default fn_generar_id('BAN', 'seq_bancos'),
    ban_nombre  varchar(50) not null unique,
    estado_ban  char(3)     not null default 'ACT'
        constraint chk_bancos_estado check (estado_ban in ('ACT', 'INA'))
);

create table centros_costos (
    id_centrocosto          char(10)      primary key default fn_generar_id('CCO', 'seq_centros_costos'),
    id_departamento         char(10)      not null references departamentos (id_departamento),
    cco_nombre              varchar(50)   not null unique,
    cco_presupuestomensual  numeric(12,2) not null default 0
        constraint chk_ccostos_presupuesto check (cco_presupuestomensual >= 0),
    estado_cco              char(3)       not null default 'ACT'
        constraint chk_ccostos_estado check (estado_cco in ('ACT', 'INA'))
);

create table tipo_cuenta (
    id_tipo_cta      char(3)     primary key,
    tip_descripcion  varchar(20) not null
);

-- cue_DEBE00..13 / cue_HABER00..13: 00 = saldo inicial, 01..12 = meses, 13 = cierre.
create table cuentas (
    id_cuenta        varchar(15)   primary key,
    cue_descripcion  varchar(60)   not null,
    cue_tipo         char(3)       not null references tipo_cuenta (id_tipo_cta),
    cue_es_detalle   boolean       not null default true,  -- solo las cuentas de detalle reciben asientos
    cue_debe00  numeric(12,2) not null default 0, cue_debe01  numeric(12,2) not null default 0,
    cue_debe02  numeric(12,2) not null default 0, cue_debe03  numeric(12,2) not null default 0,
    cue_debe04  numeric(12,2) not null default 0, cue_debe05  numeric(12,2) not null default 0,
    cue_debe06  numeric(12,2) not null default 0, cue_debe07  numeric(12,2) not null default 0,
    cue_debe08  numeric(12,2) not null default 0, cue_debe09  numeric(12,2) not null default 0,
    cue_debe10  numeric(12,2) not null default 0, cue_debe11  numeric(12,2) not null default 0,
    cue_debe12  numeric(12,2) not null default 0, cue_debe13  numeric(12,2) not null default 0,
    cue_haber00 numeric(12,2) not null default 0, cue_haber01 numeric(12,2) not null default 0,
    cue_haber02 numeric(12,2) not null default 0, cue_haber03 numeric(12,2) not null default 0,
    cue_haber04 numeric(12,2) not null default 0, cue_haber05 numeric(12,2) not null default 0,
    cue_haber06 numeric(12,2) not null default 0, cue_haber07 numeric(12,2) not null default 0,
    cue_haber08 numeric(12,2) not null default 0, cue_haber09 numeric(12,2) not null default 0,
    cue_haber10 numeric(12,2) not null default 0, cue_haber11 numeric(12,2) not null default 0,
    cue_haber12 numeric(12,2) not null default 0, cue_haber13 numeric(12,2) not null default 0,
    user_id          char(10)      default fn_usuario_actual(),
    estado_cue       char(3)       not null default 'ACT'
        constraint chk_cuentas_estado check (estado_cue in ('ACT', 'INA'))
);

create table asientos (
    id_asiento       char(10)      primary key default fn_generar_id('ASI', 'seq_asientos'),
    asi_descripcion  varchar(60)   not null,
    asi_total_debe   numeric(12,2) not null default 0,
    asi_total_haber  numeric(12,2) not null default 0,
    asi_fechahora    timestamptz   not null default now(),
    asi_origen       char(3)       not null default 'MAN'
        constraint chk_asientos_origen check (asi_origen in ('MAN', 'COM', 'VEN', 'AJU', 'NOM')),
    asi_documento    char(10),     -- documento que lo generó (OC, FAC, AJU, PAG)
    user_id          char(10)      default fn_usuario_actual(),
    estado_asi       char(3)       not null default 'ABI'
        constraint chk_asientos_estado check (estado_asi in ('ABI', 'PEN', 'ERR', 'ANU', 'APR')),
    constraint chk_asientos_totales check (asi_total_debe >= 0 and asi_total_haber >= 0)
);

create table ctaxasi (
    id_asiento      char(10)      not null references asientos (id_asiento),
    cxa_linea       smallint      not null,
    id_cuenta       varchar(15)   not null references cuentas (id_cuenta),
    id_centrocosto  char(10)      references centros_costos (id_centrocosto),
    cxa_debe        numeric(12,2) not null default 0,
    cxa_haber       numeric(12,2) not null default 0,
    estado_cxa      char(3)       not null default 'ABI'
        constraint chk_ctaxasi_estado check (estado_cxa in ('ABI', 'PEN', 'ERR', 'ANU', 'APR')),
    constraint pk_ctaxasi primary key (id_asiento, cxa_linea),
    constraint chk_ctaxasi_valores check (cxa_debe >= 0 and cxa_haber >= 0 and (cxa_debe > 0) <> (cxa_haber > 0))
);

/* -------------------------------------------------------------------------
   FK CIRCULAR: responsable del departamento
   ------------------------------------------------------------------------- */
alter table departamentos
    add constraint fk_departamentos_responsable foreign key (id_empleado) references empleados (id_empleado);


/* >>>>>>>>>>>>>>>>>>>> 02_indices.sql <<<<<<<<<<<<<<<<<<<< */

/* =========================================================================
   DOMUS FUEGO - Script 02: ÍNDICES
   Las PK y UNIQUE ya crean su propio índice. Aquí se indexan las FK,
   estados y fechas que usan los listados y reportes.
   ========================================================================= */

-- Compras
create index if not exists idx_proveedores_nombre on proveedores (prv_nombre);
create index if not exists idx_proveedores_ciudad on proveedores (id_ciudad);
create index if not exists idx_proveedores_estado on proveedores (estado_prv);
create index if not exists idx_compras_proveedor on compras (id_proveedor);
create index if not exists idx_compras_fecha on compras (oc_fecha);
create index if not exists idx_compras_estado on compras (estado_oc);
create index if not exists idx_insxoc_insumo on insxoc (id_insumo);
create index if not exists idx_recepciones_compra on recepciones (id_compra);
create index if not exists idx_recepciones_estado on recepciones (estado_rec);
create index if not exists idx_insxrec_insumo on insxrec (id_insumo);

-- Inventario
create index if not exists idx_insumos_categoria on insumos (id_categoria);
create index if not exists idx_insumos_um on insumos (id_um_base);
create index if not exists idx_insumos_estado on insumos (estado_ins);
create index if not exists idx_conversiones_insumo on conversiones_um (id_insumo);
create index if not exists idx_insxprv_insumo on insxprv (id_insumo);
-- Índice clave para FEFO: lotes activos de un insumo ordenados por caducidad
create index if not exists idx_lotes_fefo on lotes_insumos (id_insumo, lot_fecha_caducidad, lot_fecha_ingreso)
    where estado_lot = 'ACT';
create index if not exists idx_lotes_recibo on lotes_insumos (id_recibo);
create index if not exists idx_lotes_produccion on lotes_insumos (id_produccion);
create index if not exists idx_lotes_caducidad on lotes_insumos (lot_fecha_caducidad);
create index if not exists idx_ajustes_empleado on ajustes (id_empleado);
create index if not exists idx_ajustes_fecha on ajustes (aju_fechahora);
create index if not exists idx_ajustes_estado on ajustes (estado_aju);
create index if not exists idx_insxaju_lote on insxaju (id_lote, id_insumo);
create index if not exists idx_producciones_insumo on producciones (id_insumo);
create index if not exists idx_producciones_estado on producciones (estado_prd);
create index if not exists idx_recetas_sub_insumo on recetas_subreceta (id_insumo);
create index if not exists idx_movimientos_insumo_fecha on movimientos_inventario (id_insumo, mov_fechahora);
create index if not exists idx_movimientos_lote on movimientos_inventario (id_lote);
create index if not exists idx_movimientos_documento on movimientos_inventario (mov_documento);

-- Menú
create index if not exists idx_productos_categoria on productos_menu (id_categoria);
create index if not exists idx_productos_estado on productos_menu (estado_prod);
create index if not exists idx_recetas_insumo on recetas (id_insumo);
create index if not exists idx_modificadores_grupo on modificadores (id_grupo);
create index if not exists idx_productosxgrupos_grupo on productosxgrupos (id_grupo);
create index if not exists idx_mxi_insumo on modificadoresxinsumos (id_insumo);

-- Ventas
create index if not exists idx_clientes_nombre on clientes (cli_nombre);
create index if not exists idx_clientes_ciudad on clientes (id_ciudad);
create index if not exists idx_facturas_cliente on facturas (id_cliente);
create index if not exists idx_facturas_empleado on facturas (id_empleado);
create index if not exists idx_facturas_fecha on facturas (fac_fecha);
create index if not exists idx_facturas_estado on facturas (estado_fac);
create index if not exists idx_proxfac_producto on proxfac (id_producto);
create index if not exists idx_proxfacxmod_modificador on proxfacxmod (id_modificador);
create index if not exists idx_comandas_estado_area on comandas (estado_com, com_area);
create index if not exists ix_comandas_factura on comandas (id_factura);
create index if not exists idx_proxcom_linea on proxcom (id_factura, pxf_linea);
create index if not exists idx_reservas_fecha on reservas (res_fecha, res_hora);
create index if not exists idx_reservas_estado on reservas (estado_res);
create index if not exists idx_reservas_cliente on reservas (id_cliente);

-- Talento humano
create index if not exists idx_empleados_departamento on empleados (id_departamento);
create index if not exists idx_empleados_apellido on empleados (emp_apellido1);
create index if not exists idx_empleados_estado on empleados (estado_emp);
create index if not exists idx_departamentos_responsable on departamentos (id_empleado);
create index if not exists idx_cxe_empleado on cargosxempleado (id_empleado);
create index if not exists idx_cargas_empleado on cargas (id_empleado);
create index if not exists idx_pagxemp_empleado on pagxemp (id_empleado);
create index if not exists idx_bxe_bonificacion on bonxempxpag (id_bonificacion);
create index if not exists idx_dxe_descuento on desxempxpag (id_descuento);

-- Contabilidad
create index if not exists idx_centros_departamento on centros_costos (id_departamento);
create index if not exists idx_cuentas_tipo on cuentas (cue_tipo);
create index if not exists idx_asientos_fecha on asientos (asi_fechahora);
create index if not exists idx_asientos_estado on asientos (estado_asi);
create index if not exists idx_asientos_documento on asientos (asi_documento);
create index if not exists idx_ctaxasi_cuenta on ctaxasi (id_cuenta);
create index if not exists idx_ctaxasi_centro on ctaxasi (id_centrocosto);

-- Seguridad
create index if not exists idx_uxr_rol on usuariosxroles (id_rol);
create index if not exists idx_rxp_permiso on rolesxpermisos (id_permiso);
create index if not exists idx_log_fecha on log_auditoria (log_fechahora);
create index if not exists idx_log_tabla on log_auditoria (log_tablaafectada);
create index if not exists idx_log_usuario on log_auditoria (id_usuario);


/* >>>>>>>>>>>>>>>>>>>> 03_funciones.sql <<<<<<<<<<<<<<<<<<<< */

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


/* >>>>>>>>>>>>>>>>>>>> 04_triggers.sql <<<<<<<<<<<<<<<<<<<< */

/* =========================================================================
   DOMUS FUEGO - Script 04: TRIGGERS
   Reglas de negocio que se disparan con los cambios de estado:
   - OC aprobada        -> recepción pendiente + asiento contable
   - Recepción recibida -> conversión de unidades + lotes (FEFO) + kárdex
   - Venta aprobada     -> descuento FEFO por receta y modificadores,
                           comandas para Cocina/Barra + asiento contable
   - Ajuste aprobado    -> mermas/caducidad por lote + asiento contable
   - Producción         -> consume insumos básicos y crea lote de la sub-receta
   - Rol de pagos       -> asiento contable
   - Asiento aprobado   -> validación de partida doble + mayorización
   Al final: auditoría CRUD de todas las tablas.
   ========================================================================= */

/* =========================================================================
   TOTALES DE CABECERAS
   ========================================================================= */

-- IVA y total de la OC a partir del subtotal.
create or replace function fn_trg_compras_totales()
returns trigger language plpgsql set search_path = public as $$
begin
    new.oc_iva := round(new.oc_subtotal * fn_parametro('IVA_TARIFA')::numeric, 2);
    new.oc_total := new.oc_subtotal + new.oc_iva;
    return new;
end;
$$;

drop trigger if exists trg_compras_totales on compras;
create trigger trg_compras_totales
before insert or update of oc_subtotal on compras
for each row execute function fn_trg_compras_totales();

create or replace function fn_trg_insxoc_subtotal()
returns trigger language plpgsql set search_path = public as $$
begin
    new.ixo_subtotal := round(new.ixo_cantidad * new.ixo_valor, 2);
    return new;
end;
$$;

drop trigger if exists trg_insxoc_subtotal on insxoc;
create trigger trg_insxoc_subtotal
before insert or update of ixo_cantidad, ixo_valor on insxoc
for each row execute function fn_trg_insxoc_subtotal();

create or replace function fn_trg_insxoc_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_compra char(10) := case when tg_op = 'DELETE' then old.id_compra else new.id_compra end;
begin
    update compras
    set oc_subtotal = (select coalesce(sum(ixo_subtotal), 0) from insxoc
                       where id_compra = v_id_compra and estado_ixo <> 'ANU')
    where id_compra = v_id_compra;
    return null;
end;
$$;

drop trigger if exists trg_insxoc_recalcular on insxoc;
create trigger trg_insxoc_recalcular
after insert or delete or update of ixo_cantidad, ixo_valor on insxoc
for each row execute function fn_trg_insxoc_recalcular();

-- IVA y total de la factura a partir de subtotal y descuento.
create or replace function fn_trg_facturas_totales()
returns trigger language plpgsql set search_path = public as $$
begin
    new.fac_iva := round((new.fac_subtotal - new.fac_descuento) * fn_parametro('IVA_TARIFA')::numeric, 2);
    new.fac_total := (new.fac_subtotal - new.fac_descuento) + new.fac_iva;
    return new;
end;
$$;

drop trigger if exists trg_facturas_totales on facturas;
create trigger trg_facturas_totales
before insert or update of fac_subtotal, fac_descuento on facturas
for each row execute function fn_trg_facturas_totales();

create or replace function fn_trg_proxfac_subtotal()
returns trigger language plpgsql set search_path = public as $$
begin
    new.pxf_subtotal := round(new.pxf_cantidad * new.pxf_precio, 2);
    return new;
end;
$$;

drop trigger if exists trg_proxfac_subtotal on proxfac;
create trigger trg_proxfac_subtotal
before insert or update of pxf_cantidad, pxf_precio on proxfac
for each row execute function fn_trg_proxfac_subtotal();

create or replace function fn_trg_proxfac_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_factura char(10) := case when tg_op = 'DELETE' then old.id_factura else new.id_factura end;
begin
    update facturas
    set fac_subtotal = (select coalesce(sum(pxf_subtotal), 0) from proxfac
                        where id_factura = v_id_factura and estado_pxf <> 'ANU')
    where id_factura = v_id_factura;
    return null;
end;
$$;

drop trigger if exists trg_proxfac_recalcular on proxfac;
create trigger trg_proxfac_recalcular
after insert or delete or update of pxf_cantidad, pxf_precio on proxfac
for each row execute function fn_trg_proxfac_recalcular();

/* =========================================================================
   COMPRAS: APROBACIÓN / ANULACIÓN DE LA ORDEN DE COMPRA
   ========================================================================= */
create or replace function fn_trg_compras_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_recibo  char(10);
    v_id_asiento char(10);
    v_lineas     int;
begin
    if old.estado_oc = new.estado_oc then
        return new;
    end if;

    if old.estado_oc = 'ABI' and new.estado_oc = 'APR' then
        select count(*) into v_lineas from insxoc where id_compra = new.id_compra and estado_ixo <> 'ANU';
        if v_lineas = 0 then
            raise exception 'La orden de compra % no tiene insumos.', new.id_compra;
        end if;

        update insxoc set estado_ixo = 'APR' where id_compra = new.id_compra and estado_ixo = 'ABI';

        -- 1. Recepción pendiente para Bodega con el detalle a recibir
        insert into recepciones (id_compra, rec_descripcion, rec_num_produc, estado_rec)
        values (new.id_compra, 'Recepción de ' || new.id_compra, v_lineas, 'PEN')
        returning id_recibo into v_id_recibo;

        insert into insxrec (id_recibo, id_insumo, id_um_compra, ixr_cantidad, estado_ixr)
        select v_id_recibo, id_insumo, id_um_compra, ixo_cantidad, 'PEN'
        from insxoc where id_compra = new.id_compra and estado_ixo = 'APR';

        -- 2. Asiento contable: Inventario + IVA compras (DEBE) contra Proveedores (HABER)
        v_id_asiento := fn_asiento_generar('Compra ' || new.id_compra, 'COM', new.id_compra);
        perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', new.oc_subtotal, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IVA_COMPRAS', new.oc_iva, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_PROVEEDORES', 0, new.oc_total);

    elsif old.estado_oc = 'ABI' and new.estado_oc = 'ANU' then
        update insxoc set estado_ixo = 'ANU' where id_compra = new.id_compra;
    else
        raise exception 'Transición de estado no permitida en la OC %: % -> %.', new.id_compra, old.estado_oc, new.estado_oc;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_compras_estado on compras;
create trigger trg_compras_estado
before update of estado_oc on compras
for each row execute function fn_trg_compras_estado();

/* =========================================================================
   RECEPCIONES: INGRESO A BODEGA -> CONVERSIÓN DE UNIDADES Y LOTES
   Cantidad_Base = Cantidad_Recibida x factor_conversion
   Costo por unidad base = Valor unitario de compra / factor_conversion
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

drop trigger if exists trg_recepciones_estado on recepciones;
create trigger trg_recepciones_estado
before update of estado_rec on recepciones
for each row execute function fn_trg_recepciones_estado();

/* =========================================================================
   LOTES -> STOCK Y COSTO PROMEDIO DEL INSUMO
   INSUMO (costo) -> COSTO DE RECETA DE LOS PLATOS QUE LO USAN
   ========================================================================= */
create or replace function fn_trg_lotes_sync()
returns trigger language plpgsql set search_path = public as $$
begin
    perform fn_recalcular_insumo(new.id_insumo);
    return null;
end;
$$;

drop trigger if exists trg_lotes_sync on lotes_insumos;
create trigger trg_lotes_sync
after insert or update of lot_qty_disponible, lot_costo_unitario, estado_lot on lotes_insumos
for each row execute function fn_trg_lotes_sync();

create or replace function fn_trg_insumos_costo()
returns trigger language plpgsql set search_path = public as $$
begin
    update productos_menu p
    set pro_costo_receta = fn_costo_receta(p.id_producto)
    where p.id_producto in (select r.id_producto from recetas r where r.id_insumo = new.id_insumo);
    return null;
end;
$$;

drop trigger if exists trg_insumos_costo on insumos;
create trigger trg_insumos_costo
after update of ins_costo_promedio on insumos
for each row
when (old.ins_costo_promedio is distinct from new.ins_costo_promedio)
execute function fn_trg_insumos_costo();

create or replace function fn_trg_recetas_costo()
returns trigger language plpgsql set search_path = public as $$
begin
    if tg_op in ('UPDATE', 'DELETE') then
        update productos_menu set pro_costo_receta = fn_costo_receta(id_producto) where id_producto = old.id_producto;
    end if;
    if tg_op in ('INSERT', 'UPDATE') then
        update productos_menu set pro_costo_receta = fn_costo_receta(id_producto) where id_producto = new.id_producto;
    end if;
    return null;
end;
$$;

drop trigger if exists trg_recetas_costo on recetas;
create trigger trg_recetas_costo
after insert or update or delete on recetas
for each row execute function fn_trg_recetas_costo();

/* =========================================================================
   AJUSTES DE INVENTARIO (mermas, caducidad, daño, robo, conteo)
   Pérdida: DEBE Pérdida por deterioro/merma | HABER Inventario
   Sobrante (conteo): DEBE Inventario | HABER Otros ingresos
   ========================================================================= */
create or replace function fn_trg_ajustes_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_linea      record;
    v_lote       record;
    v_nuevo      numeric;
    v_perdida    numeric := 0;
    v_sobrante   numeric := 0;
    v_lineas     int := 0;
    v_id_asiento char(10);
begin
    if old.estado_aju = new.estado_aju then
        return new;
    end if;

    if old.estado_aju = 'ABI' and new.estado_aju = 'APR' then
        for v_linea in
            select id_lote, id_insumo, ixa_cantidad, ixa_tipo_motivo
            from insxaju
            where id_ajuste = new.id_ajuste and estado_ixa = 'ABI'
            order by id_insumo, id_lote
        loop
            select id_lote, lot_qty_disponible, lot_costo_unitario, estado_lot into v_lote
            from lotes_insumos where id_lote = v_linea.id_lote
            for update;

            if v_lote.estado_lot = 'CAD' then
                raise exception 'El lote % ya fue dado de baja por caducidad.', v_linea.id_lote;
            end if;
            v_nuevo := v_lote.lot_qty_disponible + v_linea.ixa_cantidad;
            if v_nuevo < 0 then
                raise exception 'El lote % solo tiene % disponibles; no se puede ajustar %.',
                    v_linea.id_lote, v_lote.lot_qty_disponible, v_linea.ixa_cantidad;
            end if;

            update lotes_insumos
            set lot_qty_disponible = v_nuevo,
                estado_lot = case
                    when v_linea.ixa_tipo_motivo = 'CADUCIDAD' and v_nuevo = 0 then 'CAD'
                    when v_nuevo = 0 then 'AGO'
                    else 'ACT' end
            where id_lote = v_linea.id_lote;

            update insxaju
            set ixa_qty_ajustada = v_nuevo, estado_ixa = 'APR'
            where id_ajuste = new.id_ajuste and id_lote = v_linea.id_lote;

            insert into movimientos_inventario (id_insumo, id_lote, mov_tipo, mov_documento, mov_cantidad, mov_costo_unitario)
            values (v_linea.id_insumo, v_linea.id_lote, 'AJU', new.id_ajuste, v_linea.ixa_cantidad, v_lote.lot_costo_unitario);

            if v_linea.ixa_cantidad < 0 then
                v_perdida := v_perdida + abs(v_linea.ixa_cantidad) * v_lote.lot_costo_unitario;
            else
                v_sobrante := v_sobrante + v_linea.ixa_cantidad * v_lote.lot_costo_unitario;
            end if;
            v_lineas := v_lineas + 1;
        end loop;

        if v_lineas = 0 then
            raise exception 'El ajuste % no tiene lotes para ajustar.', new.id_ajuste;
        end if;
        new.aju_num_produc := v_lineas;

        v_perdida := round(v_perdida, 2);
        v_sobrante := round(v_sobrante, 2);
        if v_perdida > 0 or v_sobrante > 0 then
            v_id_asiento := fn_asiento_generar('Ajuste de inventario ' || new.id_ajuste, 'AJU', new.id_ajuste);
            perform fn_asiento_linea(v_id_asiento, 'CTA_PERDIDA_INVENTARIO', v_perdida, 0);
            perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', 0, v_perdida);
            perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', v_sobrante, 0);
            perform fn_asiento_linea(v_id_asiento, 'CTA_OTROS_INGRESOS', 0, v_sobrante);
        end if;

    elsif old.estado_aju = 'ABI' and new.estado_aju = 'ANU' then
        update insxaju set estado_ixa = 'ANU' where id_ajuste = new.id_ajuste;
    else
        raise exception 'Transición de estado no permitida en el ajuste %: % -> %.', new.id_ajuste, old.estado_aju, new.estado_aju;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_ajustes_estado on ajustes;
create trigger trg_ajustes_estado
before update of estado_aju on ajustes
for each row execute function fn_trg_ajustes_estado();

/* =========================================================================
   PRODUCCIÓN DE SUB-RECETAS (guacamole, pico de gallo, sirope...)
   Consume insumos básicos por FEFO y crea un lote nuevo de la sub-receta
   con el costo real de lo consumido.
   ========================================================================= */
create or replace function fn_trg_producciones_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_insumo record;
    v_ing    record;
    v_factor numeric;
    v_costo  numeric := 0;
    v_lineas int := 0;
begin
    if old.estado_prd = new.estado_prd then
        return new;
    end if;

    if old.estado_prd = 'ABI' and new.estado_prd = 'APR' then
        select ins_descripcion, ins_es_subreceta, ins_rendimiento_receta, ins_dias_vida_util, ins_es_perecedero
        into v_insumo
        from insumos where id_insumo = new.id_insumo;

        if not v_insumo.ins_es_subreceta then
            raise exception '"%" no es una sub-receta.', trim(v_insumo.ins_descripcion);
        end if;

        v_factor := new.prd_cantidad / v_insumo.ins_rendimiento_receta;

        for v_ing in
            select id_insumo, rsu_cantidad, rsu_porcentaje_merma
            from recetas_subreceta where id_subreceta = new.id_insumo
            order by id_insumo
        loop
            v_costo := v_costo + fn_consumir_fefo(
                v_ing.id_insumo,
                v_ing.rsu_cantidad * (1 + v_ing.rsu_porcentaje_merma / 100) * v_factor,
                'PRC', new.id_produccion);
            v_lineas := v_lineas + 1;
        end loop;

        if v_lineas = 0 then
            raise exception 'La sub-receta "%" no tiene ingredientes definidos.', trim(v_insumo.ins_descripcion);
        end if;

        if new.prd_fecha_caducidad is null and v_insumo.ins_dias_vida_util is not null then
            new.prd_fecha_caducidad := fn_hoy() + v_insumo.ins_dias_vida_util;
        end if;
        if v_insumo.ins_es_perecedero and new.prd_fecha_caducidad is null then
            raise exception 'La producción de "%" requiere fecha de caducidad.', trim(v_insumo.ins_descripcion);
        end if;

        new.prd_costo_total := round(v_costo, 2);
        perform fn_crear_lote(new.id_insumo, 'PRD', new.prd_cantidad, v_costo / new.prd_cantidad,
                              new.prd_fecha_caducidad, null, new.id_produccion, null, new.id_produccion);

    elsif old.estado_prd = 'ABI' and new.estado_prd = 'ANU' then
        null;
    else
        raise exception 'Transición de estado no permitida en la producción %: % -> %.', new.id_produccion, old.estado_prd, new.estado_prd;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_producciones_estado on producciones;
create trigger trg_producciones_estado
before update of estado_prd on producciones
for each row execute function fn_trg_producciones_estado();

/* =========================================================================
   VENTAS: APROBACIÓN DE LA FACTURA
   1. Descuento FEFO de cada insumo (receta x cantidad + modificadores).
      Los insumos se procesan en orden de id para evitar bloqueos cruzados.
   2. Costo real por línea (desde el kárdex).
   3. Comandas para Cocina y Barra.
   4. Asiento: Caja/Bancos/Clientes (DEBE) | Ventas + IVA (HABER)
               Costo de ventas (DEBE)      | Inventario (HABER)
   ========================================================================= */

-- Insumos que requiere cada línea de una factura (receta + modificadores, con merma).
create or replace function fn_factura_requerimientos(p_id_factura char(10))
returns table (pxf_linea smallint, id_insumo char(10), cantidad numeric)
language sql
stable
set search_path = public
as $$
    select l.pxf_linea, r.id_insumo, l.pxf_cantidad * r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100)
    from proxfac l
    join recetas r on r.id_producto = l.id_producto
    where l.id_factura = p_id_factura and l.estado_pxf <> 'ANU'
    union all
    select l.pxf_linea, mi.id_insumo, l.pxf_cantidad * mi.mxi_cantidad * (1 + mi.mxi_porcentaje_merma / 100)
    from proxfac l
    join proxfacxmod m on m.id_factura = l.id_factura and m.pxf_linea = l.pxf_linea
    join modificadoresxinsumos mi on mi.id_modificador = m.id_modificador
    where l.id_factura = p_id_factura and l.estado_pxf <> 'ANU';
$$;

create or replace function fn_trg_facturas_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id_asiento char(10);
    v_costo      numeric;
    v_cta_cobro  varchar(40);
begin
    if old.estado_fac = new.estado_fac then
        return new;
    end if;

    if old.estado_fac = 'ABI' and new.estado_fac = 'APR' then
        if not exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf <> 'ANU') then
            raise exception 'La factura % no tiene productos.', new.id_factura;
        end if;
        if exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf = 'ABI') then
            raise exception 'Hay productos sin enviar a cocina o barra: envíalos o quítalos antes de cobrar.';
        end if;

        select coalesce(sum(pxf_costo), 0) into v_costo
        from proxfac where id_factura = new.id_factura and estado_pxf in ('APR', 'ANU');
        new.fac_costo_total := v_costo;

        -- Asiento contable de la venta
        v_cta_cobro := case new.fac_formapago
                           when 'EFECTIVO' then 'CTA_CAJA'
                           when 'CREDITO' then 'CTA_CLIENTES'
                           else 'CTA_BANCOS' end;
        v_id_asiento := fn_asiento_generar('Venta ' || new.id_factura, 'VEN', new.id_factura);
        perform fn_asiento_linea(v_id_asiento, v_cta_cobro, new.fac_total, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_VENTAS', 0, new.fac_subtotal - new.fac_descuento);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IVA_VENTAS', 0, new.fac_iva);
        perform fn_asiento_linea(v_id_asiento, 'CTA_COSTO_VENTAS', v_costo, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_INVENTARIO', 0, v_costo);

    elsif old.estado_fac = 'ABI' and new.estado_fac = 'ANU' then
        if exists (select 1 from proxfac where id_factura = new.id_factura and estado_pxf = 'APR') then
            raise exception 'Ya se enviaron productos a cocina o barra: la cuenta se cobra. Si algo no se sirvió, cancela su comanda.';
        end if;
        update proxfac set estado_pxf = 'ANU' where id_factura = new.id_factura;
    else
        raise exception 'Transición de estado no permitida en la factura %: % -> %.', new.id_factura, old.estado_fac, new.estado_fac;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_facturas_estado on facturas;
create trigger trg_facturas_estado
before update of estado_fac on facturas
for each row execute function fn_trg_facturas_estado();

/* =========================================================================
   COMANDAS: PEN -> PRE (en preparación) -> ENT (entregada) | CAN
   ========================================================================= */
create or replace function fn_trg_comandas_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_subtotal numeric;
begin
    if old.estado_com = new.estado_com then
        return new;
    end if;

    if old.estado_com = 'PEN' and new.estado_com = 'PRE' then
        update proxcom set estado_pxc = 'PRE' where id_comanda = new.id_comanda and estado_pxc = 'PEN';
    elsif old.estado_com in ('PEN', 'PRE') and new.estado_com = 'ENT' then
        update proxcom
        set estado_pxc = 'ENT',
            pxc_qty_entregada = case when pxc_qty_entregada = 0 then pxc_cantidad else pxc_qty_entregada end
        where id_comanda = new.id_comanda and estado_pxc in ('PEN', 'PRE');
        new.com_fecha_despacho := now();
    elsif old.estado_com in ('PEN', 'PRE') and new.estado_com = 'CAN' then
        update proxcom set estado_pxc = 'CAN' where id_comanda = new.id_comanda;
        if (select estado_fac from facturas where id_factura = new.id_factura for update) = 'ABI' then
            update proxfac l set estado_pxf = 'ANU'
            where l.id_factura = new.id_factura
              and l.pxf_linea in (select c.pxf_linea from proxcom c where c.id_comanda = new.id_comanda);
            select coalesce(sum(pxf_subtotal), 0) into v_subtotal
            from proxfac where id_factura = new.id_factura and estado_pxf <> 'ANU';
            update facturas
            set fac_descuento   = case when fac_descuento >= v_subtotal then 0 else fac_descuento end,
                fac_subtotal    = v_subtotal,
                fac_costo_total = (select coalesce(sum(pxf_costo), 0) from proxfac where id_factura = new.id_factura and estado_pxf in ('APR', 'ANU'))
            where id_factura = new.id_factura;
        end if;
    else
        raise exception 'Transición de estado no permitida en la comanda %: % -> %.', new.id_comanda, old.estado_com, new.estado_com;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_comandas_estado on comandas;
create trigger trg_comandas_estado
before update of estado_com on comandas
for each row execute function fn_trg_comandas_estado();

/* =========================================================================
   RESERVAS
   PEN -> CNF (confirmada) -> ASI (asistió) | NAS (no asistió)
   PEN/CNF -> CAN (cancelada)
   ========================================================================= */
create or replace function fn_trg_reservas_validar()
returns trigger language plpgsql set search_path = public as $$
begin
    new.res_nombre_contacto := trim(new.res_nombre_contacto);
    new.res_telefono := trim(new.res_telefono);
    if tg_op = 'INSERT' and new.res_fecha < fn_hoy() then
        raise exception 'La fecha de la reserva no puede ser anterior a hoy.';
    end if;

    if tg_op = 'UPDATE' and old.estado_res <> new.estado_res then
        if not ((old.estado_res = 'PEN' and new.estado_res in ('CNF', 'CAN', 'ASI', 'NAS')) or
                (old.estado_res = 'CNF' and new.estado_res in ('CAN', 'ASI', 'NAS'))) then
            raise exception 'Transición de estado no permitida en la reserva %: % -> %.', new.id_reserva, old.estado_res, new.estado_res;
        end if;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_reservas_validar on reservas;
create trigger trg_reservas_validar
before insert or update on reservas
for each row execute function fn_trg_reservas_validar();

/* =========================================================================
   TALENTO HUMANO: ROL DE PAGOS
   ========================================================================= */
create or replace function fn_trg_pagxemp_neto()
returns trigger language plpgsql set search_path = public as $$
begin
    new.pxe_valor_neto := new.pxe_sueldo + new.pxe_bonificaciones - new.pxe_descuentos;
    if new.pxe_valor_neto < 0 then
        raise exception 'Los descuentos del empleado % superan su sueldo más bonificaciones.', new.id_empleado;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_pagxemp_neto on pagxemp;
create trigger trg_pagxemp_neto
before insert or update of pxe_sueldo, pxe_bonificaciones, pxe_descuentos on pagxemp
for each row execute function fn_trg_pagxemp_neto();

create or replace function fn_trg_pagxemp_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_pago     char(10) := case when tg_op = 'DELETE' then old.id_pago else new.id_pago end;
    v_empleado char(10) := case when tg_op = 'DELETE' then old.id_empleado else new.id_empleado end;
begin
    update pagxemp
    set pxe_bonificaciones = (select coalesce(sum(bxe_valor), 0) from bonxempxpag
                              where id_pago = v_pago and id_empleado = v_empleado and estado_bxe <> 'ANU'),
        pxe_descuentos = (select coalesce(sum(dxe_valor), 0) from desxempxpag
                          where id_pago = v_pago and id_empleado = v_empleado and estado_dxe <> 'ANU')
    where id_pago = v_pago and id_empleado = v_empleado;
    return null;
end;
$$;

drop trigger if exists trg_bonxempxpag_recalcular on bonxempxpag;
create trigger trg_bonxempxpag_recalcular
after insert or delete or update of bxe_valor, estado_bxe on bonxempxpag
for each row execute function fn_trg_pagxemp_recalcular();

drop trigger if exists trg_desxempxpag_recalcular on desxempxpag;
create trigger trg_desxempxpag_recalcular
after insert or delete or update of dxe_valor, estado_dxe on desxempxpag
for each row execute function fn_trg_pagxemp_recalcular();

-- Rol aprobado: DEBE Gasto sueldos (sueldo + bonos) | HABER IESS por pagar (descuentos) + Bancos (neto)
create or replace function fn_trg_pagos_estado()
returns trigger language plpgsql set search_path = public as $$
declare
    v_tot        record;
    v_id_asiento char(10);
begin
    if old.estado_pag = new.estado_pag then
        return new;
    end if;

    if old.estado_pag = 'ABI' and new.estado_pag = 'APR' then
        select count(*) as empleados,
               coalesce(sum(pxe_sueldo), 0) as sueldos, coalesce(sum(pxe_bonificaciones), 0) as bonos,
               coalesce(sum(pxe_descuentos), 0) as descuentos, coalesce(sum(pxe_valor_neto), 0) as neto
        into v_tot
        from pagxemp where id_pago = new.id_pago and estado_pxe <> 'ANU';

        if v_tot.empleados = 0 then
            raise exception 'El rol de pagos % no tiene empleados.', new.id_pago;
        end if;

        update pagxemp set estado_pxe = 'APR' where id_pago = new.id_pago and estado_pxe = 'ABI';
        update bonxempxpag set estado_bxe = 'APR' where id_pago = new.id_pago and estado_bxe = 'ABI';
        update desxempxpag set estado_dxe = 'APR' where id_pago = new.id_pago and estado_dxe = 'ABI';

        v_id_asiento := fn_asiento_generar('Nómina ' || new.id_pago || ' ' || new.pag_descripcion, 'NOM', new.id_pago);
        perform fn_asiento_linea(v_id_asiento, 'CTA_GASTO_SUELDOS', v_tot.sueldos + v_tot.bonos, 0);
        perform fn_asiento_linea(v_id_asiento, 'CTA_IESS_POR_PAGAR', 0, v_tot.descuentos);
        perform fn_asiento_linea(v_id_asiento, 'CTA_BANCOS', 0, v_tot.neto);

    elsif old.estado_pag = 'ABI' and new.estado_pag = 'ANU' then
        update pagxemp set estado_pxe = 'ANU' where id_pago = new.id_pago;
        update bonxempxpag set estado_bxe = 'ANU' where id_pago = new.id_pago;
        update desxempxpag set estado_dxe = 'ANU' where id_pago = new.id_pago;
    else
        raise exception 'Transición de estado no permitida en el rol de pagos %: % -> %.', new.id_pago, old.estado_pag, new.estado_pag;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_pagos_estado on pagos;
create trigger trg_pagos_estado
before update of estado_pag on pagos
for each row execute function fn_trg_pagos_estado();

/* =========================================================================
   CONTABILIDAD
   ========================================================================= */

-- Solo se registran asientos en cuentas de DETALLE y ACTIVAS.
create or replace function fn_trg_ctaxasi_validar()
returns trigger language plpgsql set search_path = public as $$
declare
    v_cuenta record;
begin
    select cue_es_detalle, estado_cue into v_cuenta from cuentas where id_cuenta = new.id_cuenta;
    if not v_cuenta.cue_es_detalle or v_cuenta.estado_cue <> 'ACT' then
        raise exception 'La cuenta % no es una cuenta de detalle activa.', new.id_cuenta;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_ctaxasi_validar on ctaxasi;
create trigger trg_ctaxasi_validar
before insert or update of id_cuenta on ctaxasi
for each row execute function fn_trg_ctaxasi_validar();

create or replace function fn_trg_ctaxasi_recalcular()
returns trigger language plpgsql set search_path = public as $$
declare
    v_id char(10) := case when tg_op = 'DELETE' then old.id_asiento else new.id_asiento end;
begin
    update asientos a
    set asi_total_debe = s.debe, asi_total_haber = s.haber
    from (select coalesce(sum(cxa_debe), 0) as debe, coalesce(sum(cxa_haber), 0) as haber
          from ctaxasi where id_asiento = v_id and estado_cxa <> 'ANU') s
    where a.id_asiento = v_id;
    return null;
end;
$$;

drop trigger if exists trg_ctaxasi_recalcular on ctaxasi;
create trigger trg_ctaxasi_recalcular
after insert or delete or update of cxa_debe, cxa_haber on ctaxasi
for each row execute function fn_trg_ctaxasi_recalcular();

-- Aprobación con verificación de partida doble y mayorización.
create or replace function fn_trg_asientos_estado()
returns trigger language plpgsql set search_path = public as $$
begin
    if old.estado_asi = new.estado_asi then
        return new;
    end if;

    if old.estado_asi in ('ABI', 'PEN', 'ERR') and new.estado_asi = 'APR' then
        if new.asi_total_debe <> new.asi_total_haber or new.asi_total_debe = 0 then
            raise exception 'Partida doble: el asiento % no cuadra (Debe % / Haber %).',
                new.id_asiento, new.asi_total_debe, new.asi_total_haber;
        end if;
        update ctaxasi set estado_cxa = 'APR' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
        perform fn_mayorizar_asiento(new.id_asiento);
    elsif old.estado_asi in ('ABI', 'PEN', 'ERR') and new.estado_asi = 'ANU' then
        update ctaxasi set estado_cxa = 'ANU' where id_asiento = new.id_asiento;
    elsif old.estado_asi in ('ABI', 'PEN') and new.estado_asi = 'ERR' then
        update ctaxasi set estado_cxa = 'ERR' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
    elsif old.estado_asi = 'ERR' and new.estado_asi = 'ABI' then
        update ctaxasi set estado_cxa = 'ABI' where id_asiento = new.id_asiento and estado_cxa <> 'ANU';
    else
        raise exception 'Transición de estado no permitida en el asiento %: % -> %.', new.id_asiento, old.estado_asi, new.estado_asi;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_asientos_estado on asientos;
create trigger trg_asientos_estado
before update of estado_asi on asientos
for each row execute function fn_trg_asientos_estado();

/* =========================================================================
   CANTIDADES ENTERAS EN UNIDADES CONTABLES Y TARIFA DE IVA VÁLIDA
   En unidades, cajas, botellas o paquetes la cantidad va en enteros; en
   kilos, libras o litros admite decimales. IVA_TARIFA: proporción 0–1.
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

-- Un documento aprobado, anulado o cerrado no se elimina: ni el encabezado
-- ni sus líneas (parche 15). Los argumentos: tabla del documento, columna
-- que lo identifica, columna de estado y estados en que sigue abierto.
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

/* =========================================================================
   AUDITORÍA CRUD COMPLETA (un solo trigger genérico para todas las tablas)
   Guarda el registro anterior y el nuevo en JSONB. Los cambios de estado
   se registran como UPDATE-APROBAR, UPDATE-ANULAR, UPDATE-RECIBIR, etc.
   La API debe fijar por transacción:
     select set_config('app.id_usuario', 'USR0000001', true);
     select set_config('app.ip', '190.0.0.1', true);
   ========================================================================= */
create or replace function fn_trg_auditoria()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    v_old    jsonb;
    v_new    jsonb;
    v_accion varchar(20) := tg_op;
    v_estado text;
begin
    if tg_op in ('UPDATE', 'DELETE') then
        v_old := to_jsonb(old) - 'usr_passwordhash' - 'usr_tokenrecuperacion';
    end if;
    if tg_op in ('INSERT', 'UPDATE') then
        v_new := to_jsonb(new) - 'usr_passwordhash' - 'usr_tokenrecuperacion';
    end if;

    if tg_op = 'UPDATE' then
        if v_old = v_new then
            return null;
        end if;
        select v_new ->> k into v_estado
        from jsonb_object_keys(v_new) as k
        where k like 'estado\_%' and (v_new -> k) is distinct from (v_old -> k)
        limit 1;
        v_accion := case v_estado
            when 'APR' then 'UPDATE-APROBAR'
            when 'ANU' then 'UPDATE-ANULAR'
            when 'REC' then 'UPDATE-RECIBIR'
            when 'ENT' then 'UPDATE-ENTREGAR'
            when 'ERR' then 'UPDATE-ERROR'
            else 'UPDATE' end;
    end if;

    insert into log_auditoria (id_usuario, log_tablaafectada, log_accion, log_ip, log_valoranterior, log_valornuevo)
    values (fn_usuario_actual(), upper(tg_table_name), v_accion, nullif(current_setting('app.ip', true), ''), v_old, v_new);
    return null;
end;
$$;

do $$
declare
    v_tabla text;
begin
    foreach v_tabla in array array[
        'ciudades', 'unidades_medida', 'categorias', 'parametros',
        'departamentos', 'cargos', 'empleados', 'cargosxempleado', 'cargas',
        'pagos', 'pagxemp', 'bonificaciones', 'bonxempxpag', 'descuentos', 'desxempxpag',
        'usuarios', 'roles', 'usuariosxroles', 'permisos', 'rolesxpermisos',
        'insumos', 'conversiones_um', 'proveedores', 'insxprv', 'compras', 'insxoc', 'recepciones', 'insxrec',
        'recetas_subreceta', 'producciones', 'lotes_insumos', 'ajustes', 'insxaju',
        'productos_menu', 'recetas', 'grupos_modificadores', 'modificadores', 'productosxgrupos', 'modificadoresxinsumos',
        'clientes', 'facturas', 'proxfac', 'proxfacxmod', 'comandas', 'proxcom', 'reservas',
        'bancos', 'centros_costos', 'tipo_cuenta', 'cuentas', 'asientos', 'ctaxasi'
    ]
    loop
        execute format('drop trigger if exists trg_aud_%1$s on %1$I', v_tabla);
        execute format('create trigger trg_aud_%1$s after insert or update or delete on %1$I
                        for each row execute function fn_trg_auditoria()', v_tabla);
    end loop;
end;
$$;


/* >>>>>>>>>>>>>>>>>>>> 05_vistas.sql <<<<<<<<<<<<<<<<<<<< */

/* =========================================================================
   DOMUS FUEGO - Script 05: VISTAS
   Todas usan security_invoker = on: respetan los permisos (RLS) de quien
   consulta (recomendación de Supabase).
   ========================================================================= */

/* =========================================================================
   COMPRAS
   ========================================================================= */
create or replace view vw_compras_proveedores with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, c.oc_fechaentrega,
    p.id_proveedor, p.prv_nombre as proveedor, p.prv_ruc_ced as ruc_ced, p.prv_telefono as telefono,
    ci.ciu_descripcion as ciudad,
    c.oc_subtotal, c.oc_iva, c.oc_total,
    c.estado_oc, fn_traducir_estado(c.estado_oc) as estado_descripcion
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
join ciudades ci on ci.id_ciudad = p.id_ciudad;

create or replace view vw_detalle_compras with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, p.id_proveedor, p.prv_nombre as proveedor,
    i.id_insumo, i.ins_descripcion as insumo,
    d.ixo_cantidad as cantidad, um.um_descripcion as unidad_compra,
    d.ixo_valor as valor_unitario, d.ixo_subtotal as subtotal_insumo,
    d.estado_ixo as estado_detalle
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
join insxoc d on d.id_compra = c.id_compra
join insumos i on i.id_insumo = d.id_insumo
join unidades_medida um on um.id_unidad_medida = d.id_um_compra;

create or replace view vw_compras_recepciones with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, c.oc_fechaentrega, p.prv_nombre as proveedor, c.oc_total,
    c.estado_oc as estado_compra,
    r.id_recibo, r.rec_descripcion as descripcion_recepcion, r.rec_fechahora as fecha_recepcion,
    r.rec_num_produc as numero_insumos_recibidos, r.estado_rec as estado_recepcion
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
left join recepciones r on r.id_compra = c.id_compra;

-- Lo que Bodega debe recibir (sin valores de compra: el bodeguero no ve precios).
create or replace view vw_insumos_recibidos with (security_invoker = on) as
select
    r.id_recibo, r.id_compra, r.rec_fechahora as fecha_recepcion, r.estado_rec,
    i.id_insumo, i.ins_descripcion as insumo, i.ins_es_perecedero as es_perecedero,
    d.id_um_compra as unidad_compra,
    d.ixr_cantidad as cantidad_solicitada, d.ixr_qty_recibida as cantidad_recibida,
    d.ixr_cantidad - d.ixr_qty_recibida as diferencia,
    d.ixr_lote_proveedor as lote_proveedor, d.ixr_fecha_caducidad as fecha_caducidad,
    d.ixr_motivo as motivo, d.estado_ixr as estado_detalle
from recepciones r
join insxrec d on d.id_recibo = r.id_recibo
join insumos i on i.id_insumo = d.id_insumo;

/* =========================================================================
   INVENTARIO
   ========================================================================= */
create or replace view vw_insumos_inventario with (security_invoker = on) as
select
    i.id_insumo, i.ins_descripcion as insumo, c.cat_nombre as categoria,
    i.id_um_base as unidad_base, um.um_descripcion as unidad_descripcion,
    i.ins_stock_actual as stock_actual, i.ins_stock_minimo as stock_minimo,
    (i.ins_stock_actual <= i.ins_stock_minimo) as bajo_minimo,
    i.ins_costo_promedio as costo_promedio,
    round(i.ins_stock_actual * i.ins_costo_promedio, 2) as valor_inventario,
    i.ins_es_perecedero as es_perecedero, i.ins_es_subreceta as es_subreceta,
    (select min(l.lot_fecha_caducidad) from lotes_insumos l
     where l.id_insumo = i.id_insumo and l.estado_lot = 'ACT') as proxima_caducidad,
    i.estado_ins as estado
from insumos i
join unidades_medida um on um.id_unidad_medida = i.id_um_base
left join categorias c on c.id_categoria = i.id_categoria;

create or replace view vw_conversiones_insumos with (security_invoker = on) as
select
    i.id_insumo, i.ins_descripcion as insumo, cv.id_um_origen as unidad_compra,
    cv.factor_conversion, cv.id_um_destino as unidad_base,
    '1 ' || trim(cv.id_um_origen) || ' = ' || cv.factor_conversion::numeric(12,2) || ' ' || trim(cv.id_um_destino) as equivalencia
from conversiones_um cv
join insumos i on i.id_insumo = cv.id_insumo;

-- Lotes activos ordenados por FEFO, con días para vencer.
create or replace view vw_lotes_fefo with (security_invoker = on) as
select
    l.id_lote, i.id_insumo, i.ins_descripcion as insumo, l.lot_origen, l.id_recibo, l.id_produccion,
    l.lot_codigo_proveedor, l.lot_fecha_ingreso, l.lot_fecha_caducidad,
    (l.lot_fecha_caducidad - fn_hoy()) as dias_para_vencer,
    case when l.lot_fecha_caducidad is null then 'SIN CADUCIDAD'
         when l.lot_fecha_caducidad < fn_hoy() then 'VENCIDO'
         when l.lot_fecha_caducidad <= fn_hoy() + 3 then 'POR VENCER'
         else 'VIGENTE' end as alerta,
    l.lot_qty_inicial, l.lot_qty_disponible, i.id_um_base as unidad,
    l.lot_costo_unitario, round(l.lot_qty_disponible * l.lot_costo_unitario, 2) as valor,
    l.estado_lot
from lotes_insumos l
join insumos i on i.id_insumo = l.id_insumo
where l.estado_lot = 'ACT'
order by i.ins_descripcion, l.lot_fecha_caducidad nulls last, l.lot_fecha_ingreso;

-- Kárdex de inventario.
create or replace view vw_kardex with (security_invoker = on) as
select
    m.id_movimiento, m.mov_fechahora, i.id_insumo, i.ins_descripcion as insumo, m.id_lote,
    m.mov_tipo,
    case m.mov_tipo when 'INI' then 'Inventario inicial' when 'REC' then 'Recepción de compra'
                    when 'VEN' then 'Venta' when 'AJU' then 'Ajuste'
                    when 'PRC' then 'Consumo en producción' when 'PRP' then 'Producción de sub-receta' end as tipo_descripcion,
    m.mov_documento, m.mov_cantidad, i.id_um_base as unidad, m.mov_costo_unitario,
    round(m.mov_cantidad * m.mov_costo_unitario, 2) as valor,
    m.user_id
from movimientos_inventario m
join insumos i on i.id_insumo = m.id_insumo;

create or replace view vw_ajustes_inventario with (security_invoker = on) as
select
    a.id_ajuste, a.aju_fechahora as fecha_ajuste, a.aju_descripcion as descripcion_ajuste,
    a.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.id_lote, i.id_insumo, i.ins_descripcion as insumo,
    d.ixa_cantidad as cantidad_ajuste, d.ixa_qty_ajustada as saldo_lote_ajustado,
    d.ixa_tipo_motivo as motivo, d.ixa_observacion as observacion,
    round(d.ixa_cantidad * l.lot_costo_unitario, 2) as valor,
    a.estado_aju as estado_ajuste, d.estado_ixa as estado_detalle
from ajustes a
join insxaju d on d.id_ajuste = a.id_ajuste
join insumos i on i.id_insumo = d.id_insumo
join lotes_insumos l on l.id_lote = d.id_lote
join empleados e on e.id_empleado = a.id_empleado;

create or replace view vw_producciones with (security_invoker = on) as
select
    p.id_produccion, p.prd_fechahora, i.id_insumo, i.ins_descripcion as subreceta,
    p.prd_cantidad, i.id_um_base as unidad, p.prd_costo_total,
    case when p.prd_cantidad > 0 then round(p.prd_costo_total / p.prd_cantidad, 4) end as costo_unitario,
    p.prd_fecha_caducidad, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    p.estado_prd
from producciones p
join insumos i on i.id_insumo = p.id_insumo
join empleados e on e.id_empleado = p.id_empleado;

/* =========================================================================
   MENÚ, RECETAS Y COSTEO
   ========================================================================= */
create or replace view vw_recetas_detalle with (security_invoker = on) as
select
    p.id_producto, p.pro_descripcion as producto, c.cat_nombre as categoria,
    i.id_insumo, i.ins_descripcion as insumo,
    r.rec_cantidad as cantidad, i.id_um_base as unidad, r.rec_porcentaje_merma as merma_pct,
    round(r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100), 2) as cantidad_bruta,
    i.ins_costo_promedio as costo_unitario,
    round(r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100) * i.ins_costo_promedio, 4) as costo_linea,
    r.rec_instrucciones as instrucciones
from recetas r
join productos_menu p on p.id_producto = r.id_producto
join categorias c on c.id_categoria = p.id_categoria
join insumos i on i.id_insumo = r.id_insumo;

-- Food cost real vs objetivo y precio sugerido por plato.
create or replace view vw_costeo_menu with (security_invoker = on) as
select
    p.id_producto, c.cat_nombre as categoria, p.pro_descripcion as producto,
    p.pro_costo_receta as costo_receta, p.pro_precio_venta as precio_venta,
    fn_calcular_food_cost(p.pro_costo_receta, p.pro_precio_venta) as food_cost_real_pct,
    round(c.cat_food_cost_objetivo * 100, 2) as food_cost_objetivo_pct,
    case when c.cat_food_cost_objetivo is not null
         then round(p.pro_costo_receta / c.cat_food_cost_objetivo, 2) end as precio_sugerido,
    p.pro_precio_venta - p.pro_costo_receta as margen_contribucion,
    exists (select 1 from recetas r where r.id_producto = p.id_producto) as tiene_receta,
    fn_disponibilidad_producto(p.id_producto) as porciones_disponibles,
    p.estado_prod
from productos_menu p
join categorias c on c.id_categoria = p.id_categoria;

create or replace view vw_productos_sin_receta with (security_invoker = on) as
select p.id_producto, c.cat_nombre as categoria, p.pro_descripcion as producto, p.pro_precio_venta
from productos_menu p
join categorias c on c.id_categoria = p.id_categoria
where p.estado_prod = 'ACT'
  and not exists (select 1 from recetas r where r.id_producto = p.id_producto);

create or replace view vw_menu_modificadores with (security_invoker = on) as
select
    p.id_producto, p.pro_descripcion as producto,
    g.id_grupo, g.gmo_nombre as grupo, g.gmo_min_seleccion as minimo, g.gmo_max_seleccion as maximo,
    m.id_modificador, m.mod_nombre as modificador, m.mod_precio_extra as precio_extra,
    pg.pxg_orden, m.mod_orden
from productosxgrupos pg
join productos_menu p on p.id_producto = pg.id_producto
join grupos_modificadores g on g.id_grupo = pg.id_grupo and g.estado_gmo = 'ACT'
join modificadores m on m.id_grupo = g.id_grupo and m.estado_mod = 'ACT';

/* =========================================================================
   VENTAS, COMANDAS Y RESERVAS
   ========================================================================= */
create or replace view vw_facturas_clientes with (security_invoker = on) as
select
    f.id_factura, f.fac_fecha, c.id_cliente, c.cli_nombre as cliente, c.cli_ruc_ced as ruc_ced,
    c.cli_telefono as telefono, ci.ciu_descripcion as ciudad,
    f.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as atendido_por,
    f.fac_descripcion as descripcion, f.fac_formapago as forma_pago,
    f.fac_subtotal, f.fac_descuento, f.fac_iva, f.fac_total, f.fac_costo_total,
    f.estado_fac as estado, fn_traducir_estado(f.estado_fac) as estado_descripcion
from facturas f
join clientes c on c.id_cliente = f.id_cliente
join ciudades ci on ci.id_ciudad = c.id_ciudad
join empleados e on e.id_empleado = f.id_empleado;

create or replace view vw_detalle_ventas with (security_invoker = on) as
select
    f.id_factura, f.fac_fecha as fecha_factura, c.id_cliente, c.cli_nombre as cliente,
    d.pxf_linea as linea, p.id_producto, p.pro_descripcion as producto,
    (select string_agg(m.mod_nombre, ', ' order by m.mod_nombre)
     from proxfacxmod x join modificadores m on m.id_modificador = x.id_modificador
     where x.id_factura = d.id_factura and x.pxf_linea = d.pxf_linea) as modificadores,
    d.pxf_observacion as observacion,
    d.pxf_cantidad as cantidad, d.pxf_precio as precio_unitario, d.pxf_subtotal as subtotal,
    d.pxf_costo as costo, d.estado_pxf as estado_detalle
from facturas f
join clientes c on c.id_cliente = f.id_cliente
join proxfac d on d.id_factura = f.id_factura
join productos_menu p on p.id_producto = d.id_producto;

-- Pantalla de cocina / barra: comandas abiertas con sus platos y modificadores.
create or replace view vw_comandas_pendientes with (security_invoker = on) as
select
    co.id_comanda, co.com_area as area, co.id_factura, co.com_fechahora,
    round(extract(epoch from (now() - co.com_fechahora)) / 60)::int as minutos_espera,
    pc.pxf_linea as linea, p.pro_descripcion as producto, pc.pxc_cantidad as cantidad,
    (select string_agg(m.mod_nombre, ', ' order by m.mod_nombre)
     from proxfacxmod x join modificadores m on m.id_modificador = x.id_modificador
     where x.id_factura = pc.id_factura and x.pxf_linea = pc.pxf_linea) as modificadores,
    pc.pxc_motivo as observacion,
    co.estado_com as estado_comanda, pc.estado_pxc as estado_linea
from comandas co
join proxcom pc on pc.id_comanda = co.id_comanda
join productos_menu p on p.id_producto = pc.id_producto
where co.estado_com in ('PEN', 'PRE');

create or replace view vw_reservas_agenda with (security_invoker = on) as
select
    r.id_reserva, r.res_fecha as fecha, r.res_hora as hora, r.res_num_personas as personas,
    r.res_nombre_contacto as contacto, r.res_telefono as telefono, r.res_mail as mail,
    r.res_ocasion as ocasion, r.res_observaciones as observaciones, r.res_origen as origen,
    r.id_cliente, c.cli_nombre as cliente,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as confirmada_por,
    r.res_fecha_registro, r.estado_res as estado, fn_traducir_estado(r.estado_res) as estado_descripcion
from reservas r
left join clientes c on c.id_cliente = r.id_cliente
left join empleados e on e.id_empleado = r.id_empleado;

/* =========================================================================
   TALENTO HUMANO
   ========================================================================= */
create or replace view vw_empleados_departamentos with (security_invoker = on) as
select
    e.id_empleado, e.emp_cedula as cedula, e.emp_apellido1 as apellido1, e.emp_apellido2 as apellido2,
    e.emp_nombre1 as nombre1, e.emp_nombre2 as nombre2,
    fn_formato_nombre(e.emp_nombre1, e.emp_nombre2, e.emp_apellido1, e.emp_apellido2) as nombre_completo,
    e.emp_sexo as sexo, e.emp_fechanacimiento as fecha_nacimiento, fn_calcular_edad(e.emp_fechanacimiento) as edad,
    e.emp_sueldo as sueldo, e.emp_direccion as direccion, e.emp_telefono as telefono, e.emp_celular as celular,
    e.emp_mail as mail, d.id_departamento, d.dep_nombre as departamento,
    (d.id_empleado = e.id_empleado) as es_responsable,
    e.estado_emp as estado
from empleados e
join departamentos d on d.id_departamento = e.id_departamento;

create or replace view vw_empleados_cargos with (security_invoker = on) as
select
    e.id_empleado, e.emp_cedula as cedula,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    c.id_cargo, c.cgo_descripcion as cargo,
    ce.cxe_fecha_inicio as fecha_inicio, ce.cxe_fecha_fin as fecha_fin, ce.estado_cxe as estado
from empleados e
join cargosxempleado ce on ce.id_empleado = e.id_empleado
join cargos c on c.id_cargo = ce.id_cargo;

create or replace view vw_cargas_empleados with (security_invoker = on) as
select
    e.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    c.id_carga, c.car_cedula as cedula_carga, c.car_apellido1 as apellido1, c.car_nombre1 as nombre1,
    c.car_sexo as sexo, c.car_fechanacimiento as fecha_nacimiento, fn_calcular_edad(c.car_fechanacimiento) as edad,
    c.car_parentesco as parentesco, c.estado_car as estado
from empleados e
join cargas c on c.id_empleado = e.id_empleado;

create or replace view vw_pagos_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, p.pag_fecha_inicio as fecha_inicio, p.pag_fecha_fin as fecha_fin,
    e.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    pe.pxe_sueldo as sueldo, pe.pxe_bonificaciones as bonificaciones, pe.pxe_descuentos as descuentos,
    pe.pxe_valor_neto as valor_neto, p.estado_pag as estado_rol, pe.estado_pxe as estado
from pagos p
join pagxemp pe on pe.id_pago = p.id_pago
join empleados e on e.id_empleado = pe.id_empleado;

create or replace view vw_bonificaciones_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    b.id_bonificacion, b.bon_descripcion as bonificacion, x.bxe_fecha as fecha, x.bxe_valor as valor,
    x.estado_bxe as estado
from bonxempxpag x
join pagos p on p.id_pago = x.id_pago
join empleados e on e.id_empleado = x.id_empleado
join bonificaciones b on b.id_bonificacion = x.id_bonificacion;

create or replace view vw_descuentos_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.id_descuento, d.des_descripcion as descuento, x.dxe_fecha as fecha, x.dxe_valor as valor,
    x.estado_dxe as estado
from desxempxpag x
join pagos p on p.id_pago = x.id_pago
join empleados e on e.id_empleado = x.id_empleado
join descuentos d on d.id_descuento = x.id_descuento;

create or replace view vw_centros_costos with (security_invoker = on) as
select
    cc.id_centrocosto, cc.cco_nombre as centro_costo, cc.cco_presupuestomensual as presupuesto,
    d.id_departamento, d.dep_nombre as departamento, cc.estado_cco as estado
from centros_costos cc
join departamentos d on d.id_departamento = cc.id_departamento;

/* =========================================================================
   CONTABILIDAD
   ========================================================================= */
create or replace view vw_plan_cuentas with (security_invoker = on) as
select
    c.id_cuenta, c.cue_descripcion as cuenta, t.id_tipo_cta, t.tip_descripcion as tipo_cuenta,
    c.cue_es_detalle as es_detalle,
    (c.cue_debe00 + c.cue_debe01 + c.cue_debe02 + c.cue_debe03 + c.cue_debe04 + c.cue_debe05 + c.cue_debe06
     + c.cue_debe07 + c.cue_debe08 + c.cue_debe09 + c.cue_debe10 + c.cue_debe11 + c.cue_debe12 + c.cue_debe13) as total_debe,
    (c.cue_haber00 + c.cue_haber01 + c.cue_haber02 + c.cue_haber03 + c.cue_haber04 + c.cue_haber05 + c.cue_haber06
     + c.cue_haber07 + c.cue_haber08 + c.cue_haber09 + c.cue_haber10 + c.cue_haber11 + c.cue_haber12 + c.cue_haber13) as total_haber,
    c.estado_cue as estado
from cuentas c
join tipo_cuenta t on t.id_tipo_cta = c.cue_tipo;

create or replace view vw_detalle_asientos with (security_invoker = on) as
select
    a.id_asiento, a.asi_fechahora as fecha_asiento, a.asi_descripcion as descripcion_asiento,
    a.asi_origen as origen, a.asi_documento as documento, a.estado_asi as estado_asiento,
    d.cxa_linea as linea, c.id_cuenta, c.cue_descripcion as cuenta, cc.cco_nombre as centro_costo,
    d.cxa_debe as debe, d.cxa_haber as haber, d.estado_cxa as estado_detalle
from asientos a
join ctaxasi d on d.id_asiento = a.id_asiento
join cuentas c on c.id_cuenta = d.id_cuenta
left join centros_costos cc on cc.id_centrocosto = d.id_centrocosto;

create or replace view vw_resumen_asientos with (security_invoker = on) as
select
    a.id_asiento, a.asi_fechahora as fecha_asiento, a.asi_descripcion as descripcion,
    a.asi_origen as origen, a.asi_documento as documento,
    a.asi_total_debe as total_debe, a.asi_total_haber as total_haber,
    (a.asi_total_debe = a.asi_total_haber) as cuadrado,
    a.user_id as usuario, a.estado_asi as estado, fn_traducir_estado(a.estado_asi) as estado_descripcion
from asientos a;

/* =========================================================================
   SEGURIDAD
   ========================================================================= */
create or replace view vw_acceso_usuarios with (security_invoker = on) as
select
    u.id_usuario, u.usr_username as usuario, u.auth_uid, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.dep_nombre as departamento,
    (select string_agg(r.rol_nombre, ', ' order by r.rol_nombre)
     from usuariosxroles ur join roles r on r.id_rol = ur.id_rol
     where ur.id_usuario = u.id_usuario and ur.estado_uxr = 'ACT') as roles,
    u.usr_ultimoacceso as ultimo_acceso, u.usr_intentosfallidos as intentos_fallidos,
    u.estado_usr as estado_usuario
from usuarios u
join empleados e on e.id_empleado = u.id_empleado
join departamentos d on d.id_departamento = e.id_departamento;

create or replace view vw_matriz_permisos with (security_invoker = on) as
select
    r.id_rol, r.rol_nombre as rol, p.id_permiso, p.prm_modulo as modulo, p.prm_accion as accion,
    p.prm_descripcion as descripcion_permiso
from roles r
join rolesxpermisos rp on rp.id_rol = r.id_rol and rp.estado_rxp = 'ACT'
join permisos p on p.id_permiso = rp.id_permiso and p.estado_prm = 'ACT';

-- LEFT JOIN: también muestra acciones del sistema o de usuarios no identificados.
create or replace view vw_log_auditoria with (security_invoker = on) as
select
    l.id_log, l.log_fechahora as fecha, coalesce(u.usr_username, 'SISTEMA') as usuario_responsable,
    l.log_tablaafectada as tabla, l.log_accion as accion_realizada, l.log_ip as direccion_ip,
    l.log_valoranterior as valor_anterior, l.log_valornuevo as valor_nuevo
from log_auditoria l
left join usuarios u on u.id_usuario = l.id_usuario;


/* >>>>>>>>>>>>>>>>>>>> 06_procedimientos.sql <<<<<<<<<<<<<<<<<<<< */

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


/* >>>>>>>>>>>>>>>>>>>> 07_seguridad_rls.sql <<<<<<<<<<<<<<<<<<<< */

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


/* >>>>>>>>>>>>>>>>>>>> 08_datos_semilla.sql <<<<<<<<<<<<<<<<<<<< */

/* =========================================================================
   DOMUS FUEGO - Script 08: DATOS SEMILLA
   - Menú REAL de Domus Fuego (categorías, platos y precios de la carta).
   - Catálogos, plan de cuentas, roles y permisos.
   - DATOS DE EJEMPLO (revisar con el restaurante): insumos y sus costos,
     recetas/escandallos, proveedores, empleados e inventario inicial.
   ========================================================================= */

/* -------------------------------------------------------------------------
   PARÁMETROS DEL SISTEMA
   ------------------------------------------------------------------------- */
insert into parametros (par_clave, par_valor, par_descripcion) values
    ('IVA_TARIFA',               '0.15',          'Tarifa de IVA vigente en Ecuador'),
    ('ZONA_HORARIA',             'America/Guayaquil', 'Zona horaria del restaurante'),
    ('RESERVA_HORA_INICIO',      '12:00',         'Primera hora aceptada para reservas'),
    ('RESERVA_HORA_FIN',         '22:00',         'Última hora aceptada para reservas'),
    ('RESERVA_MINUTOS_ANTICIPACION', '30',        'Anticipación mínima de una reserva web (minutos)'),
    ('RESERVA_DIAS_MAX',         '60',            'Días hacia adelante que se puede reservar'),
    ('RESERVA_MAX_PERSONAS_WEB', '20',            'Máximo de personas por reserva desde la web'),
    ('RESERVA_MAX_ACTIVAS_TELEFONO', '3',         'Reservas pendientes/confirmadas permitidas por teléfono'),
    ('CTA_CAJA',                 '1.1.01.01.01',  'Cobros en efectivo'),
    ('CTA_BANCOS',               '1.1.01.02.01',  'Cobros con tarjeta/transferencia y pagos de nómina'),
    ('CTA_CLIENTES',             '1.1.02.05.01',  'Ventas a crédito'),
    ('CTA_INVENTARIO',           '1.1.03.01.01',  'Inventario de insumos'),
    ('CTA_IVA_COMPRAS',          '1.1.05.01.01',  'IVA pagado en compras'),
    ('CTA_PROVEEDORES',          '2.1.03.01.01',  'Cuentas por pagar a proveedores'),
    ('CTA_IVA_VENTAS',           '2.1.04.01.01',  'IVA cobrado en ventas'),
    ('CTA_IESS_POR_PAGAR',       '2.1.05.01.01',  'Aportes al IESS retenidos'),
    ('CTA_VENTAS',               '4.1.01.01.01',  'Ingresos por ventas de alimentos y bebidas'),
    ('CTA_OTROS_INGRESOS',       '4.2.01.01.01',  'Sobrantes de inventario'),
    ('CTA_COSTO_VENTAS',         '5.1.01.01.01',  'Costo de alimentos y bebidas vendidos'),
    ('CTA_GASTO_SUELDOS',        '6.1.01.01.01',  'Gasto de sueldos y salarios'),
    ('CTA_PERDIDA_INVENTARIO',   '6.1.02.01.01',  'Pérdida por deterioro / merma de inventario');

/* -------------------------------------------------------------------------
   CATÁLOGOS GENERALES
   ------------------------------------------------------------------------- */
insert into ciudades (id_ciudad, ciu_descripcion, ciu_provincia, ciu_region) values
    ('UIO', 'Quito', 'Pichincha', 'Sierra'),
    ('SGQ', 'Sangolquí', 'Pichincha', 'Sierra'),
    ('MCH', 'Machachi', 'Pichincha', 'Sierra'),
    ('GYE', 'Guayaquil', 'Guayas', 'Costa'),
    ('CUE', 'Cuenca', 'Azuay', 'Sierra'),
    ('AMB', 'Ambato', 'Tungurahua', 'Sierra'),
    ('MEC', 'Manta', 'Manabí', 'Costa');

insert into unidades_medida (id_unidad_medida, um_descripcion, um_tipo) values
    ('GR',  'Gramo',      'MASA'),
    ('KG',  'Kilogramo',  'MASA'),
    ('LB',  'Libra',      'MASA'),
    ('ML',  'Mililitro',  'VOLUMEN'),
    ('LT',  'Litro',      'VOLUMEN'),
    ('GAL', 'Galón',      'VOLUMEN'),
    ('UNI', 'Unidad',     'UNIDAD'),
    ('BOT', 'Botella',    'EMPAQUE'),
    ('CAJ', 'Caja',       'EMPAQUE'),
    ('PAQ', 'Paquete',    'EMPAQUE');

insert into tipo_cuenta (id_tipo_cta, tip_descripcion) values
    ('ACT', 'Activo'), ('PAS', 'Pasivo'), ('PAT', 'Patrimonio'),
    ('ING', 'Ingreso'), ('COS', 'Costo'), ('GAS', 'Gasto');

insert into cuentas (id_cuenta, cue_descripcion, cue_tipo, cue_es_detalle) values
    ('1',             'ACTIVO',                                       'ACT', false),
    ('1.1.01.01.01',  'Caja general',                                 'ACT', true),
    ('1.1.01.02.01',  'Bancos - cuenta corriente',                    'ACT', true),
    ('1.1.02.05.01',  'Clientes',                                     'ACT', true),
    ('1.1.03.01.01',  'Inventario de insumos (alimentos y bebidas)',  'ACT', true),
    ('1.1.05.01.01',  'IVA en compras (crédito tributario)',          'ACT', true),
    ('2',             'PASIVO',                                       'PAS', false),
    ('2.1.03.01.01',  'Proveedores por pagar',                        'PAS', true),
    ('2.1.04.01.01',  'IVA en ventas por pagar',                      'PAS', true),
    ('2.1.05.01.01',  'Aporte IESS por pagar',                        'PAS', true),
    ('3',             'PATRIMONIO',                                   'PAT', false),
    ('3.1.01.01.01',  'Capital social',                               'PAT', true),
    ('4',             'INGRESOS',                                     'ING', false),
    ('4.1.01.01.01',  'Ventas de alimentos y bebidas',                'ING', true),
    ('4.2.01.01.01',  'Otros ingresos - sobrantes de inventario',     'ING', true),
    ('5',             'COSTOS',                                       'COS', false),
    ('5.1.01.01.01',  'Costo de alimentos y bebidas vendidos',        'COS', true),
    ('6',             'GASTOS',                                       'GAS', false),
    ('6.1.01.01.01',  'Sueldos y salarios',                           'GAS', true),
    ('6.1.02.01.01',  'Pérdida por deterioro y merma de inventario',  'GAS', true);

insert into bancos (ban_nombre) values
    ('Banco Pichincha'), ('Banco Guayaquil'), ('Produbanco'), ('Banco del Pacífico');

/* -------------------------------------------------------------------------
   TALENTO HUMANO (datos de ejemplo)
   ------------------------------------------------------------------------- */
insert into departamentos (dep_nombre, dep_telefono, dep_mail) values
    ('Administración', '022000001', 'administracion@domusfuego.ec'),
    ('Cocina',         '022000002', 'cocina@domusfuego.ec'),
    ('Barra',          '022000003', 'barra@domusfuego.ec'),
    ('Salón',          '022000004', 'salon@domusfuego.ec'),
    ('Bodega',         '022000005', 'bodega@domusfuego.ec'),
    ('Contabilidad',   '022000006', 'contabilidad@domusfuego.ec'),
    ('Talento Humano', '022000007', 'talento@domusfuego.ec');

insert into cargos (cgo_descripcion) values
    ('Administrador'), ('Chef ejecutivo'), ('Parrillero'), ('Cocinero'), ('Ayudante de cocina'),
    ('Bartender'), ('Mesero'), ('Cajero'), ('Bodeguero'), ('Contador'), ('Analista de Talento Humano');

insert into empleados (id_departamento, emp_cedula, emp_apellido1, emp_apellido2, emp_nombre1, emp_nombre2,
                       emp_sexo, emp_fechanacimiento, emp_sueldo, emp_mail)
select d.id_departamento, v.cedula, v.ape1, v.ape2, v.nom1, v.nom2, v.sexo, v.nacimiento::date, v.sueldo, v.mail
from (values
    ('Administración', '1700000001', 'Salazar', 'Mena',    'Andrea',  'Lucía',   'F', '1988-04-12', 1200.00, 'admin@domusfuego.ec'),
    ('Cocina',         '1700000002', 'Rivas',   'Ortega',  'Martín',  'Esteban', 'M', '1985-09-30', 1000.00, 'chef@domusfuego.ec'),
    ('Cocina',         '1700000003', 'Paredes', 'Lema',    'Diego',   null,      'M', '1993-01-18',  600.00, 'parrilla@domusfuego.ec'),
    ('Barra',          '1700000004', 'Cevallos','Ruiz',    'Camila',  null,      'F', '1996-07-05',  550.00, 'barra@domusfuego.ec'),
    ('Salón',          '1700000005', 'Guerrero','Pinto',   'Sofía',   'Isabel',  'F', '1999-11-22',  470.00, 'caja@domusfuego.ec'),
    ('Bodega',         '1700000006', 'Andrade', 'Toapanta','Luis',    'Alberto', 'M', '1990-03-14',  500.00, 'bodega@domusfuego.ec'),
    ('Contabilidad',   '1700000007', 'Vega',    'Cordero', 'Paola',   null,      'F', '1987-06-09',  900.00, 'contabilidad@domusfuego.ec')
) as v(depto, cedula, ape1, ape2, nom1, nom2, sexo, nacimiento, sueldo, mail)
join departamentos d on d.dep_nombre = v.depto
order by v.cedula;

update departamentos d set id_empleado = e.id_empleado
from empleados e
where e.id_departamento = d.id_departamento
  and e.emp_cedula = (select min(x.emp_cedula) from empleados x where x.id_departamento = d.id_departamento);

insert into cargosxempleado (id_cargo, id_empleado, cxe_fecha_inicio)
select c.id_cargo, e.id_empleado, date '2026-01-02'
from (values ('1700000001', 'Administrador'), ('1700000002', 'Chef ejecutivo'), ('1700000003', 'Parrillero'),
             ('1700000004', 'Bartender'), ('1700000005', 'Cajero'), ('1700000006', 'Bodeguero'),
             ('1700000007', 'Contador')) as v(cedula, cargo)
join empleados e on e.emp_cedula = v.cedula
join cargos c on c.cgo_descripcion = v.cargo;

insert into centros_costos (id_departamento, cco_nombre, cco_presupuestomensual)
select d.id_departamento, v.nombre, v.presupuesto
from (values ('Cocina', 'Producción de cocina', 8000.00), ('Barra', 'Producción de barra', 3000.00),
             ('Salón', 'Servicio en salón', 2500.00), ('Administración', 'Gastos administrativos', 4000.00)) as v(depto, nombre, presupuesto)
join departamentos d on d.dep_nombre = v.depto;

insert into bonificaciones (bon_descripcion, bon_valor) values
    ('Horas extra', 0), ('Bono por desempeño', 50.00), ('Participación 10% servicio', 0);

insert into descuentos (des_descripcion, des_valor) values
    ('Aporte personal IESS 9.45%', 0), ('Anticipo de sueldo', 0), ('Préstamo quirografario IESS', 0);

insert into parametros (par_clave, par_valor, par_descripcion)
select 'DESCUENTO_IESS', id_descuento, 'Descuento que se aplica automáticamente en la nómina'
from descuentos where des_descripcion = 'Aporte personal IESS 9.45%';

/* -------------------------------------------------------------------------
   SEGURIDAD: ROLES, PERMISOS Y USUARIO ADMINISTRADOR
   ------------------------------------------------------------------------- */
insert into roles (rol_nombre, rol_descripcion) values
    ('ADMINISTRADOR', 'Acceso total al sistema'),
    ('GERENTE',       'Consulta de todos los módulos y aprobaciones'),
    ('CAJERO',        'Punto de venta, facturación y reservas'),
    ('COCINA',        'Comandas de cocina y producción de sub-recetas'),
    ('BARRA',         'Comandas de barra'),
    ('BODEGA',        'Recepciones, lotes, ajustes y producción'),
    ('CONTADOR',      'Contabilidad y reportes financieros'),
    ('TALENTO_HUMANO','Empleados y roles de pago');

insert into permisos (prm_modulo, prm_accion, prm_descripcion)
select v.modulo, v.accion, v.descripcion
from (values
    ('COMPRAS', 'VER', 'Ver órdenes de compra y proveedores'),
    ('COMPRAS', 'CREAR', 'Crear órdenes de compra'),
    ('COMPRAS', 'APROBAR', 'Aprobar órdenes de compra'),
    ('COMPRAS', 'ANULAR', 'Anular órdenes de compra'),
    ('RECEPCIONES', 'VER', 'Ver recepciones pendientes'),
    ('RECEPCIONES', 'RECIBIR', 'Registrar y confirmar recepciones'),
    ('INVENTARIO', 'VER', 'Ver insumos, lotes y kárdex'),
    ('INVENTARIO', 'AJUSTAR', 'Crear ajustes de inventario'),
    ('INVENTARIO', 'APROBAR_AJUSTE', 'Aprobar o anular ajustes'),
    ('INVENTARIO', 'PRODUCIR', 'Registrar producción de sub-recetas'),
    ('MENU', 'VER', 'Ver carta, recetas y costeo'),
    ('MENU', 'EDITAR', 'Editar platos, precios, recetas y modificadores'),
    ('VENTAS', 'VER', 'Ver facturas'),
    ('VENTAS', 'FACTURAR', 'Crear facturas en el punto de venta'),
    ('VENTAS', 'APROBAR', 'Aprobar facturas'),
    ('VENTAS', 'ANULAR', 'Anular facturas'),
    ('COMANDAS', 'VER', 'Ver comandas pendientes'),
    ('COMANDAS', 'DESPACHAR', 'Cambiar el estado de las comandas'),
    ('RESERVAS', 'VER', 'Ver la agenda de reservas'),
    ('RESERVAS', 'GESTIONAR', 'Crear, confirmar y cancelar reservas'),
    ('TALENTO_HUMANO', 'VER', 'Ver empleados y roles de pago'),
    ('TALENTO_HUMANO', 'GESTIONAR', 'Gestionar empleados y nómina'),
    ('TALENTO_HUMANO', 'APROBAR_ROL', 'Aprobar roles de pago'),
    ('CONTABILIDAD', 'VER', 'Ver asientos y plan de cuentas'),
    ('CONTABILIDAD', 'REGISTRAR', 'Registrar asientos'),
    ('CONTABILIDAD', 'APROBAR', 'Aprobar y anular asientos'),
    ('SEGURIDAD', 'ADMINISTRAR', 'Gestionar usuarios, roles y permisos'),
    ('SEGURIDAD', 'AUDITAR', 'Consultar la bitácora de auditoría')
) as v(modulo, accion, descripcion);

insert into rolesxpermisos (id_rol, id_permiso)
select r.id_rol, p.id_permiso
from roles r
join permisos p on
    r.rol_nombre = 'ADMINISTRADOR'
    or (r.rol_nombre = 'GERENTE' and (p.prm_accion in ('VER', 'APROBAR', 'APROBAR_AJUSTE', 'APROBAR_ROL', 'AUDITAR')))
    or (r.rol_nombre = 'CAJERO' and p.prm_modulo in ('VENTAS', 'RESERVAS') and p.prm_accion <> 'ANULAR')
    or (r.rol_nombre = 'CAJERO' and p.prm_modulo in ('MENU', 'COMANDAS') and p.prm_accion = 'VER')
    or (r.rol_nombre in ('COCINA', 'BARRA') and p.prm_modulo = 'COMANDAS')
    or (r.rol_nombre = 'COCINA' and ((p.prm_modulo = 'INVENTARIO' and p.prm_accion in ('VER', 'PRODUCIR')) or (p.prm_modulo = 'MENU' and p.prm_accion = 'VER')))
    or (r.rol_nombre = 'BODEGA' and (p.prm_modulo in ('RECEPCIONES') or (p.prm_modulo = 'INVENTARIO' and p.prm_accion <> 'APROBAR_AJUSTE') or (p.prm_modulo = 'COMPRAS' and p.prm_accion in ('VER', 'CREAR'))))
    or (r.rol_nombre = 'CONTADOR' and (p.prm_modulo = 'CONTABILIDAD' or p.prm_accion = 'VER'))
    or (r.rol_nombre = 'TALENTO_HUMANO' and p.prm_modulo = 'TALENTO_HUMANO');

-- Usuario administrador (la clave se gestiona con Supabase Auth: llenar auth_uid al crearlo allí).
insert into usuarios (id_empleado, usr_username)
select id_empleado, 'admin' from empleados where emp_cedula = '1700000001';

insert into usuariosxroles (id_usuario, id_rol)
select u.id_usuario, r.id_rol from usuarios u, roles r
where u.usr_username = 'admin' and r.rol_nombre = 'ADMINISTRADOR';

/* -------------------------------------------------------------------------
   CLIENTES Y PROVEEDORES (ejemplo)
   ------------------------------------------------------------------------- */
insert into clientes (cli_nombre, cli_ruc_ced, id_ciudad, cli_direccion) values
    ('CONSUMIDOR FINAL', '9999999999999', 'UIO', 'Quito');

insert into parametros (par_clave, par_valor, par_descripcion)
select 'CLIENTE_CONSUMIDOR_FINAL', id_cliente, 'Cliente por defecto en el punto de venta'
from clientes where cli_ruc_ced = '9999999999999';

insert into clientes (cli_nombre, cli_ruc_ced, cli_celular, cli_mail, id_ciudad, cli_direccion, cli_montomaxcredito, cli_descuento) values
    ('Eventos Andinos Cía. Ltda.', '1790000000001', '0990000001', 'eventos@ejemplo.ec', 'UIO', 'Av. Amazonas y Naciones Unidas', 500.00, 5.00),
    ('Carlos Mendoza',             '1710000000',    '0990000002', 'cmendoza@ejemplo.ec', 'UIO', 'La Floresta', 0, 0);

insert into proveedores (prv_nombre, prv_ruc_ced, prv_telefono, prv_mail, id_ciudad, prv_celular, prv_direccion) values
    ('Importadora de Carnes del Plata', '1790000000101', '022100001', 'ventas@carnesdelplata.ec', 'UIO', '0991000001', 'Av. Galo Plaza Lasso N45'),
    ('Avícola y Embutidos La Sierra',   '1790000000102', '022100002', 'pedidos@lasierra.ec',      'SGQ', '0991000002', 'Vía Amaguaña km 3'),
    ('Mercado Mayorista Verde Fresco',  '1790000000103', '022100003', 'ventas@verdefresco.ec',    'UIO', '0991000003', 'Mercado Mayorista, nave 4'),
    ('Distribuidora de Licores Andes',  '1790000000104', '022100004', 'ventas@licoresandes.ec',   'UIO', '0991000004', 'Av. 10 de Agosto N30'),
    ('Distribuidora de Bebidas Norte',  '1790000000105', '022100005', 'ventas@bebidasnorte.ec',   'UIO', '0991000005', 'Panamericana Norte km 7'),
    ('Abastos Gourmet Quito',           '1790000000106', '022100006', 'ventas@abastosgourmet.ec', 'UIO', '0991000006', 'Av. Eloy Alfaro N35');

/* -------------------------------------------------------------------------
   CATEGORÍAS
   Food cost objetivo (spec): cortes 32-38%, parrilla/comida rápida 25-30%,
   cócteles/limonadas/jugos 18-25%.
   ------------------------------------------------------------------------- */
insert into categorias (cat_nombre, cat_tipo, cat_descripcion, cat_food_cost_objetivo, cat_orden) values
    ('Alitas',              'MEN', 'Todas acompañadas de mini bastones de zanahoria y apio, salsa ranch y papas fritas.', 0.2800, 1),
    ('Papas especiales',    'MEN', null, 0.2800, 2),
    ('Nachos',              'MEN', null, 0.2800, 3),
    ('Hamburguesas',        'MEN', 'Todas incluyen papas fritas.', 0.2800, 4),
    ('Cortes uruguayos',    'MEN', 'Todos incluyen ensalada fresca y papas a elección: fritas, asadas o cocinadas.', 0.3500, 5),
    ('Parrilladas',         'MEN', 'Incluyen ensalada fresca y papas a elección: fritas, asadas o cocinadas.', 0.2800, 6),
    ('Asados individuales', 'MEN', 'Incluyen ensalada fresca y papas a elección: fritas, asadas o cocinadas.', 0.2800, 7),
    ('Bebidas soft',        'MEN', null, 0.2500, 8),
    ('Limonadas',           'MEN', null, 0.2200, 9),
    ('Jugos naturales',     'MEN', null, 0.2200, 10),
    ('Cervezas',            'MEN', 'Individuales y combos.', 0.3500, 11),
    ('Cócteles de vodka',   'MEN', null, 0.2200, 12),
    ('Cócteles de ron',     'MEN', 'Ron blanco.', 0.2200, 13),
    ('Cócteles de tequila', 'MEN', null, 0.2200, 14),
    ('Cócteles de gin',     'MEN', null, 0.2200, 15),
    ('Cócteles de whisky',  'MEN', null, 0.2200, 16),
    ('Vinos',               'MEN', 'Sangría y tinto de verano.', 0.2500, 17),
    ('Carnes',              'INS', null, null, 1),
    ('Aves y embutidos',    'INS', null, null, 2),
    ('Frutas y verduras',   'INS', null, null, 3),
    ('Lácteos y huevos',    'INS', null, null, 4),
    ('Abarrotes y salsas',  'INS', null, null, 5),
    ('Panadería',           'INS', null, null, 6),
    ('Bebidas',             'INS', null, null, 7),
    ('Licores',             'INS', null, null, 8),
    ('Preparaciones',       'INS', 'Sub-recetas elaboradas en cocina o barra.', null, 9);

/* -------------------------------------------------------------------------
   MENÚ REAL DE DOMUS FUEGO (precios de la carta, sin IVA)
   ------------------------------------------------------------------------- */
insert into productos_menu (id_categoria, pro_descripcion, pro_detalle, pro_porcion, pro_precio_venta,
                            pro_requiere_preparacion, pro_area_preparacion, pro_orden)
select c.id_categoria, v.nombre, v.detalle, v.porcion, v.precio, v.area <> 'NIN', v.area, v.orden
from (values
    -- Alitas (salsa a elección: BBQ, Jack Daniel's, Honey Mustard)
    ('Alitas', 'Alitas x6',  'Salsa a elección: BBQ, Jack Daniel''s o Honey Mustard.', '6 alitas',  6.90, 'COC', 1),
    ('Alitas', 'Alitas x12', 'Salsa a elección: BBQ, Jack Daniel''s o Honey Mustard.', '12 alitas', 12.90, 'COC', 2),
    ('Alitas', 'Alitas x24', 'Salsa a elección: BBQ, Jack Daniel''s o Honey Mustard.', '24 alitas', 20.90, 'COC', 3),
    -- Papas especiales
    ('Papas especiales', 'Salchipapa',    null, null, 2.50, 'COC', 1),
    ('Papas especiales', 'Papas Tex-Mex', null, null, 5.00, 'COC', 2),
    ('Papas especiales', 'Papas Cheddar', null, null, 6.50, 'COC', 3),
    -- Nachos
    ('Nachos', 'Nachos Tex-Mex', 'Totopos, carne molida, guacamole y pico de gallo.', null, 4.00, 'COC', 1),
    ('Nachos', 'Nachos Cheese',  'Totopos, carne molida, queso cheddar, pico de gallo y mayonesa.', null, 5.00, 'COC', 2),
    -- Hamburguesas
    ('Hamburguesas', 'Hamburguesa Simple',  'Carne de res, lechuga, tomate, mayonesa y queso holandés.', null, 5.00, 'COC', 1),
    ('Hamburguesas', 'Hamburguesa Cheddar', 'Carne de res, lechuga, tomate, mayonesa y queso cheddar líquido.', null, 6.00, 'COC', 2),
    ('Hamburguesas', 'Hamburguesa Bacon',   'Carne de res, lechuga, tomate, mayonesa, queso holandés y bacon.', null, 6.00, 'COC', 3),
    ('Hamburguesas', 'Hamburguesa Doble',   '2 carnes de res, 2 quesos holandeses, lechuga, tomate, mayonesa, cebolla caramelizada y salsa de champiñón.', null, 9.00, 'COC', 4),
    -- Cortes uruguayos
    ('Cortes uruguayos', 'Picaña',            'Ensalada fresca y papas a elección.', '250 g', 18.00, 'COC', 1),
    ('Cortes uruguayos', 'Colita de cuadril', 'Ensalada fresca y papas a elección.', '250 g', 17.00, 'COC', 2),
    ('Cortes uruguayos', 'Rib eye',           'Ensalada fresca y papas a elección.', '250 g', 18.00, 'COC', 3),
    -- Parrilladas
    ('Parrilladas', 'Parrillada personal',          'Filete de pollo, chuleta de lomo, chorizo, morcilla, ensalada fresca y papas a elección.', null, 7.00, 'COC', 1),
    ('Parrilladas', 'Parrillada personal completa', 'Filete de pollo, chuleta de lomo, carne, chorizo, morcilla, ensalada fresca y papas a elección.', null, 9.90, 'COC', 2),
    ('Parrilladas', 'Parrillada para dos',          '2 filetes de pollo, 2 chuletas de lomo, 2 carnes, 2 chorizos, 2 morcillas, ensalada fresca grande y papas a elección.', null, 18.00, 'COC', 3),
    -- Asados individuales
    ('Asados individuales', 'Asado de pollo', 'Filete de pollo, chorizo, ensalada fresca y papas a elección.', null, 5.50, 'COC', 1),
    ('Asados individuales', 'Asado de carne', 'Carne, chorizo, ensalada fresca y papas a elección.', null, 5.50, 'COC', 2),
    ('Asados individuales', 'Asado de cerdo', 'Chuleta de pierna, chorizo, ensalada fresca y papas a elección.', null, 5.50, 'COC', 3),
    -- Bebidas soft
    ('Bebidas soft', 'Gaseosa',      null, null, 1.50, 'NIN', 1),
    ('Bebidas soft', 'Té helado',    null, null, 1.75, 'BAR', 2),
    ('Bebidas soft', 'Agua mineral', null, null, 1.50, 'NIN', 3),
    ('Bebidas soft', 'Agua natural', null, null, 1.25, 'NIN', 4),
    -- Limonadas
    ('Limonadas', 'Limonada de coco',       null, null, 2.50, 'BAR', 1),
    ('Limonadas', 'Limonada de frutilla',   null, null, 2.50, 'BAR', 2),
    ('Limonadas', 'Limonada de hierbabuena',null, null, 2.50, 'BAR', 3),
    ('Limonadas', 'Limonada imperial',      null, null, 2.25, 'BAR', 4),
    ('Limonadas', 'Limonada clásica',       null, null, 2.00, 'BAR', 5),
    -- Jugos naturales
    ('Jugos naturales', 'Jugo de mora',      null, null, 2.25, 'BAR', 1),
    ('Jugos naturales', 'Jugo de frutilla',  null, null, 2.25, 'BAR', 2),
    ('Jugos naturales', 'Jugo de guanábana', null, null, 2.25, 'BAR', 3),
    ('Jugos naturales', 'Jugo de maracuyá',  null, null, 2.25, 'BAR', 4),
    -- Cervezas (reventa directa y combos)
    ('Cervezas', 'Pilsener litro',      null, '1 litro',   4.50, 'NIN', 1),
    ('Cervezas', 'Club litro',          null, '1 litro',   5.00, 'NIN', 2),
    ('Cervezas', '3 Pilsener de litro', 'Combo de 3 cervezas Pilsener de litro.', '3 litros', 12.00, 'NIN', 3),
    ('Cervezas', '3 Club de litro',     'Combo de 3 cervezas Club de litro.',     '3 litros', 13.50, 'NIN', 4),
    -- Cócteles
    ('Cócteles de vodka',   'Moscow Mule',                 'Vodka, ginger ale, limón y sirope simple.', null, 6.00, 'BAR', 1),
    ('Cócteles de vodka',   'Destornillador (Screwdriver)','Vodka y jugo de naranja.', null, 5.00, 'BAR', 2),
    ('Cócteles de vodka',   'Vodka Tonic',                 'Vodka, agua tónica y limón.', null, 5.00, 'BAR', 3),
    ('Cócteles de ron',     'Mojito',                      'Ron blanco, hierbabuena, limón, sirope simple y soda.', null, 6.00, 'BAR', 1),
    ('Cócteles de ron',     'Cuba Libre',                  'Ron, Coca-Cola y limón.', null, 5.00, 'BAR', 2),
    ('Cócteles de ron',     'Piña Colada',                 'Ron blanco, jugo de piña, licor de coco, crema de leche y sirope simple.', null, 6.00, 'BAR', 3),
    ('Cócteles de tequila', 'Margarita',                   'Tequila, limón y triple sec.', null, 5.00, 'BAR', 1),
    ('Cócteles de tequila', 'Tequila Sunrise',             'Tequila, jugo de naranja y granadina.', null, 6.00, 'BAR', 2),
    ('Cócteles de tequila', 'Paloma',                      'Tequila, refresco de toronja y limón.', null, 6.00, 'BAR', 3),
    ('Cócteles de gin',     'Gin Tonic',                   'Gin, agua tónica y limón.', null, 5.00, 'BAR', 1),
    ('Cócteles de gin',     'Tom Collins',                 'Gin, limón, sirope simple y soda.', null, 6.00, 'BAR', 2),
    ('Cócteles de gin',     'Gin Fizz',                    'Gin, limón, sirope simple, soda y clara de huevo.', null, 6.00, 'BAR', 3),
    ('Cócteles de whisky',  'Whisky Sour',                 'Whisky, limón y sirope simple.', null, 6.00, 'BAR', 1),
    ('Cócteles de whisky',  'Whisky Americano',            'Whisky y Coca-Cola.', null, 5.00, 'BAR', 2),
    ('Cócteles de whisky',  'Highball',                    'Whisky y ginger ale.', null, 6.00, 'BAR', 3),
    ('Cócteles de whisky',  'Padrino',                     'Whisky y amaretto.', null, 6.00, 'BAR', 4),
    -- Vinos
    ('Vinos', 'Sangría (copa)',   null, 'Copa',  6.00, 'BAR', 1),
    ('Vinos', 'Jarra de sangría', null, 'Jarra', 18.00, 'BAR', 2),
    ('Vinos', 'Tinto de verano',  null, 'Copa',  5.00, 'BAR', 3)
) as v(categoria, nombre, detalle, porcion, precio, area, orden)
join categorias c on c.cat_nombre = v.categoria and c.cat_tipo = 'MEN';

/* -------------------------------------------------------------------------
   MODIFICADORES
   ------------------------------------------------------------------------- */
insert into grupos_modificadores (gmo_nombre, gmo_min_seleccion, gmo_max_seleccion) values
    ('Papas a elección',    1, 1),
    ('Salsa de alitas',     1, 1),
    ('Término de la carne', 0, 1);

insert into modificadores (id_grupo, mod_nombre, mod_precio_extra, mod_orden)
select g.id_grupo, v.nombre, 0, v.orden
from (values
    ('Papas a elección', 'Fritas', 1), ('Papas a elección', 'Asadas', 2), ('Papas a elección', 'Cocinadas', 3),
    ('Salsa de alitas', 'BBQ', 1), ('Salsa de alitas', 'Jack Daniel''s', 2), ('Salsa de alitas', 'Honey Mustard', 3),
    ('Término de la carne', 'Azul', 1), ('Término de la carne', 'Medio', 2),
    ('Término de la carne', 'Tres cuartos', 3), ('Término de la carne', 'Bien cocido', 4)
) as v(grupo, nombre, orden)
join grupos_modificadores g on g.gmo_nombre = v.grupo;

insert into productosxgrupos (id_producto, id_grupo, pxg_orden)
select p.id_producto, g.id_grupo, case g.gmo_nombre when 'Término de la carne' then 1 else 2 end
from productos_menu p
join categorias c on c.id_categoria = p.id_categoria
join grupos_modificadores g on
       (g.gmo_nombre = 'Papas a elección' and c.cat_nombre in ('Cortes uruguayos', 'Parrilladas', 'Asados individuales'))
    or (g.gmo_nombre = 'Término de la carne' and c.cat_nombre = 'Cortes uruguayos')
    or (g.gmo_nombre = 'Salsa de alitas' and c.cat_nombre = 'Alitas');

/* -------------------------------------------------------------------------
   INSUMOS (EJEMPLO: costos por unidad base = precio de proveedor en Quito, dic-2026,
   dividido para 1000 en GR/ML; vida útil referencial)
   ------------------------------------------------------------------------- */
insert into insumos (id_categoria, ins_descripcion, id_um_base, ins_costo_promedio, ins_stock_minimo,
                     ins_es_perecedero, ins_es_subreceta, ins_rendimiento_receta, ins_dias_vida_util)
select c.id_categoria, v.nombre, v.um, v.costo, v.minimo, v.perecedero, v.subreceta, v.rendimiento, v.vida
from (values
    -- Carnes (costo por gramo)
    ('Carnes', 'Picaña uruguaya',             'GR', 0.0240, 5000, true,  false, null::numeric, 21),
    ('Carnes', 'Colita de cuadril uruguaya',  'GR', 0.0200, 5000, true,  false, null, 21),
    ('Carnes', 'Rib eye uruguayo',            'GR', 0.0280, 5000, true,  false, null, 21),
    ('Carnes', 'Carne de res para asar',      'GR', 0.0095, 4000, true,  false, null, 7),
    ('Carnes', 'Carne molida de res',         'GR', 0.0085, 4000, true,  false, null, 4),
    ('Carnes', 'Chuleta de lomo de cerdo',    'GR', 0.0075, 3000, true,  false, null, 7),
    ('Carnes', 'Chuleta de pierna de cerdo',  'GR', 0.0065, 3000, true,  false, null, 7),
    ('Carnes', 'Tocino (bacon)',              'GR', 0.0110, 1000, true,  false, null, 15),
    -- Aves y embutidos
    ('Aves y embutidos', 'Filete de pollo',   'GR', 0.0068, 4000, true,  false, null, 5),
    ('Aves y embutidos', 'Alitas de pollo',   'UNI', 0.2500, 120, true,  false, null, 5),
    ('Aves y embutidos', 'Chorizo parrillero','UNI', 0.9000, 40,  true,  false, null, 20),
    ('Aves y embutidos', 'Morcilla',          'UNI', 0.8000, 30,  true,  false, null, 15),
    ('Aves y embutidos', 'Salchicha',         'UNI', 0.3000, 40,  true,  false, null, 20),
    -- Frutas y verduras
    ('Frutas y verduras', 'Papa',             'GR', 0.0007, 20000, true, false, null, 20),
    ('Frutas y verduras', 'Lechuga',          'GR', 0.0015, 2000, true,  false, null, 5),
    ('Frutas y verduras', 'Tomate',           'GR', 0.0010, 3000, true,  false, null, 7),
    ('Frutas y verduras', 'Cebolla',          'GR', 0.0011, 3000, true,  false, null, 15),
    ('Frutas y verduras', 'Zanahoria',        'GR', 0.0006, 2000, true,  false, null, 15),
    ('Frutas y verduras', 'Apio',             'GR', 0.0012, 1000, true,  false, null, 7),
    ('Frutas y verduras', 'Aguacate',         'GR', 0.0025, 2000, true,  false, null, 5),
    ('Frutas y verduras', 'Cilantro',         'GR', 0.0025, 200,  true,  false, null, 4),
    ('Frutas y verduras', 'Hierbabuena',      'GR', 0.0040, 200,  true,  false, null, 4),
    ('Frutas y verduras', 'Champiñón',        'GR', 0.0065, 500,  true,  false, null, 5),
    ('Frutas y verduras', 'Limón',            'UNI', 0.0600, 100, true,  false, null, 15),
    ('Frutas y verduras', 'Mora',             'GR', 0.0022, 2000, true,  false, null, 5),
    ('Frutas y verduras', 'Frutilla',         'GR', 0.0030, 2000, true,  false, null, 5),
    ('Frutas y verduras', 'Pulpa de guanábana','GR', 0.0045, 2000, true, false, null, 30),
    ('Frutas y verduras', 'Pulpa de maracuyá','GR', 0.0035, 2000, true,  false, null, 30),
    ('Frutas y verduras', 'Jugo de naranja',  'ML', 0.0022, 2000, true,  false, null, 3),
    ('Frutas y verduras', 'Jugo de piña',     'ML', 0.0022, 2000, true,  false, null, 5),
    -- Lácteos y huevos
    ('Lácteos y huevos', 'Queso holandés en láminas', 'UNI', 0.2000, 60, true, false, null, 20),
    ('Lácteos y huevos', 'Queso cheddar líquido',     'GR', 0.0090, 1000, true, false, null, 30),
    ('Lácteos y huevos', 'Crema de leche',            'ML', 0.0055, 1000, true, false, null, 10),
    ('Lácteos y huevos', 'Huevo',                     'UNI', 0.1400, 30,  true, false, null, 20),
    -- Abarrotes y salsas
    ('Abarrotes y salsas', 'Aceite vegetal',          'ML', 0.0026, 5000, false, false, null, null),
    ('Abarrotes y salsas', 'Totopos',                 'GR', 0.0070, 2000, false, false, null, null),
    ('Abarrotes y salsas', 'Sal',                     'GR', 0.0006, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Azúcar',                  'GR', 0.0011, 3000, false, false, null, null),
    ('Abarrotes y salsas', 'Mayonesa',                'GR', 0.0048, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Salsa ranch',             'ML', 0.0065, 1000, true,  false, null, 30),
    ('Abarrotes y salsas', 'Salsa BBQ',               'ML', 0.0050, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Salsa Jack Daniel''s',    'ML', 0.0100, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Salsa Honey Mustard',     'ML', 0.0070, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Leche de coco',           'ML', 0.0060, 1000, false, false, null, null),
    ('Abarrotes y salsas', 'Granadina',               'ML', 0.0065, 500,  false, false, null, null),
    -- Panadería
    ('Panadería', 'Pan de hamburguesa',               'UNI', 0.3000, 40, true, false, null, 5),
    -- Bebidas (reventa y mezcladores)
    ('Bebidas', 'Gaseosa personal',                   'UNI', 0.5500, 48, false, false, null, null),
    ('Bebidas', 'Agua mineral 500 ml',                'UNI', 0.4000, 48, false, false, null, null),
    ('Bebidas', 'Agua natural 500 ml',                'UNI', 0.3000, 48, false, false, null, null),
    ('Bebidas', 'Pilsener 1L',                        'UNI', 1.4500, 48, false, false, null, null),
    ('Bebidas', 'Club 1L',                            'UNI', 1.7500, 48, false, false, null, null),
    ('Bebidas', 'Té helado',                          'ML', 0.0014, 3000, false, false, null, null),
    ('Bebidas', 'Ginger ale',                         'ML', 0.0018, 2000, false, false, null, null),
    ('Bebidas', 'Agua tónica',                        'ML', 0.0018, 2000, false, false, null, null),
    ('Bebidas', 'Coca-Cola',                          'ML', 0.0011, 3000, false, false, null, null),
    ('Bebidas', 'Soda',                               'ML', 0.0010, 3000, false, false, null, null),
    ('Bebidas', 'Refresco de toronja',                'ML', 0.0016, 2000, false, false, null, null),
    -- Licores (costo por ml)
    ('Licores', 'Vodka',                              'ML', 0.0120, 1500, false, false, null, null),
    ('Licores', 'Ron blanco',                         'ML', 0.0115, 1500, false, false, null, null),
    ('Licores', 'Tequila blanco',                     'ML', 0.0290, 1500, false, false, null, null),
    ('Licores', 'Gin',                                'ML', 0.0260, 1500, false, false, null, null),
    ('Licores', 'Whisky',                             'ML', 0.0320, 1500, false, false, null, null),
    ('Licores', 'Triple sec',                         'ML', 0.0180, 750,  false, false, null, null),
    ('Licores', 'Licor de coco',                      'ML', 0.0200, 750,  false, false, null, null),
    ('Licores', 'Amaretto',                           'ML', 0.0290, 750,  false, false, null, null),
    ('Licores', 'Vino tinto',                         'ML', 0.0120, 3000, false, false, null, null),
    -- Preparaciones (sub-recetas: rinden una tanda de N unidades base)
    ('Preparaciones', 'Guacamole',                    'GR', 0, 500,  true,  true, 1000, 2),
    ('Preparaciones', 'Pico de gallo',                'GR', 0, 500,  true,  true, 1000, 2),
    ('Preparaciones', 'Ensalada fresca',              'GR', 0, 1000, true,  true, 1000, 1),
    ('Preparaciones', 'Cebolla caramelizada',         'GR', 0, 300,  true,  true, 1000, 4),
    ('Preparaciones', 'Salsa de champiñón',           'ML', 0, 300,  true,  true, 1000, 3),
    ('Preparaciones', 'Sirope simple',                'ML', 0, 1000, false, true, 1000, 30)
) as v(categoria, nombre, um, costo, minimo, perecedero, subreceta, rendimiento, vida)
join categorias c on c.cat_nombre = v.categoria and c.cat_tipo = 'INS';

-- Conversiones de compra -> unidad base
insert into conversiones_um (id_insumo, id_um_origen, id_um_destino, factor_conversion)
select i.id_insumo, 'KG', 'GR', 1000 from insumos i where i.id_um_base = 'GR' and not i.ins_es_subreceta
union all
select i.id_insumo, 'LB', 'GR', 453.5924 from insumos i where i.id_um_base = 'GR' and not i.ins_es_subreceta
union all
select i.id_insumo, 'LT', 'ML', 1000 from insumos i where i.id_um_base = 'ML' and not i.ins_es_subreceta
union all
select i.id_insumo, 'GAL', 'ML', 3785.4118 from insumos i
where i.ins_descripcion in ('Aceite vegetal', 'Té helado', 'Coca-Cola', 'Soda', 'Jugo de naranja', 'Jugo de piña')
union all
select i.id_insumo, 'BOT', 'ML', 750 from insumos i
where i.ins_descripcion in ('Vodka', 'Ron blanco', 'Tequila blanco', 'Gin', 'Whisky', 'Triple sec', 'Licor de coco', 'Amaretto', 'Vino tinto')
union all
select i.id_insumo, 'CAJ', 'UNI', v.factor from (values
    ('Pilsener 1L', 12), ('Club 1L', 12), ('Gaseosa personal', 24), ('Agua mineral 500 ml', 24),
    ('Agua natural 500 ml', 24), ('Huevo', 30), ('Limón', 100)) as v(nombre, factor)
join insumos i on i.ins_descripcion = v.nombre
union all
select i.id_insumo, 'PAQ', 'UNI', v.factor from (values
    ('Alitas de pollo', 50), ('Chorizo parrillero', 10), ('Morcilla', 10), ('Salchicha', 20),
    ('Queso holandés en láminas', 20), ('Pan de hamburguesa', 12)) as v(nombre, factor)
join insumos i on i.ins_descripcion = v.nombre;

-- Insumos que ofrece cada proveedor
insert into insxprv (id_proveedor, id_insumo)
select p.id_proveedor, i.id_insumo
from (values
    ('Importadora de Carnes del Plata', array['Carne de res para asar', 'Carne molida de res', 'Colita de cuadril uruguaya', 'Picaña uruguaya',
        'Rib eye uruguayo', 'Chuleta de lomo de cerdo', 'Chuleta de pierna de cerdo']),
    ('Avícola y Embutidos La Sierra', array['Alitas de pollo', 'Filete de pollo', 'Chorizo parrillero', 'Morcilla', 'Salchicha',
        'Tocino (bacon)', 'Huevo']),
    ('Mercado Mayorista Verde Fresco', array['Aguacate', 'Apio', 'Cebolla', 'Champiñón', 'Cilantro', 'Frutilla', 'Hierbabuena', 'Lechuga',
        'Limón', 'Mora', 'Papa', 'Tomate', 'Zanahoria', 'Pulpa de guanábana', 'Pulpa de maracuyá']),
    ('Distribuidora de Licores Andes', array['Amaretto', 'Gin', 'Licor de coco', 'Ron blanco', 'Tequila blanco', 'Triple sec', 'Vino tinto',
        'Vodka', 'Whisky', 'Granadina']),
    ('Distribuidora de Bebidas Norte', array['Agua mineral 500 ml', 'Agua natural 500 ml', 'Agua tónica', 'Club 1L', 'Coca-Cola',
        'Gaseosa personal', 'Ginger ale', 'Pilsener 1L', 'Refresco de toronja', 'Soda', 'Té helado', 'Jugo de naranja', 'Jugo de piña']),
    ('Abastos Gourmet Quito', array['Aceite vegetal', 'Azúcar', 'Crema de leche', 'Leche de coco', 'Mayonesa', 'Pan de hamburguesa',
        'Queso cheddar líquido', 'Queso holandés en láminas', 'Sal', 'Salsa BBQ', 'Salsa Honey Mustard', 'Salsa Jack Daniel''s',
        'Salsa ranch', 'Totopos'])
) as v (proveedor, insumos)
join proveedores p on p.prv_nombre = v.proveedor
join insumos i on i.ins_descripcion = any (v.insumos)
on conflict do nothing;

/* -------------------------------------------------------------------------
   SUB-RECETAS (ingredientes por tanda de 1000 g / 1000 ml) - EJEMPLO
   ------------------------------------------------------------------------- */
insert into recetas_subreceta (id_subreceta, id_insumo, rsu_cantidad, rsu_porcentaje_merma, rsu_instrucciones)
select s.id_insumo, i.id_insumo, v.cantidad, v.merma, v.instrucciones
from (values
    ('Guacamole', 'Aguacate', 900, 25, 'Pulpa sin cáscara ni semilla'),
    ('Guacamole', 'Tomate', 100, 5, 'Picado fino'),
    ('Guacamole', 'Cebolla', 80, 10, 'Picada fina'),
    ('Guacamole', 'Cilantro', 20, 15, null),
    ('Guacamole', 'Limón', 4, 0, 'Exprimir'),
    ('Guacamole', 'Sal', 10, 0, null),
    ('Pico de gallo', 'Tomate', 600, 5, 'Cubos pequeños'),
    ('Pico de gallo', 'Cebolla', 250, 10, 'Cubos pequeños'),
    ('Pico de gallo', 'Cilantro', 40, 15, null),
    ('Pico de gallo', 'Limón', 4, 0, 'Exprimir'),
    ('Pico de gallo', 'Sal', 10, 0, null),
    ('Ensalada fresca', 'Lechuga', 500, 15, 'Lavar y trocear'),
    ('Ensalada fresca', 'Tomate', 300, 5, 'En rodajas'),
    ('Ensalada fresca', 'Cebolla', 200, 10, 'En pluma'),
    ('Cebolla caramelizada', 'Cebolla', 1500, 10, 'Fuego lento 40 minutos'),
    ('Cebolla caramelizada', 'Azúcar', 100, 0, null),
    ('Cebolla caramelizada', 'Aceite vegetal', 50, 0, null),
    ('Salsa de champiñón', 'Champiñón', 400, 10, 'Laminado'),
    ('Salsa de champiñón', 'Crema de leche', 500, 0, null),
    ('Salsa de champiñón', 'Cebolla', 100, 10, null),
    ('Salsa de champiñón', 'Sal', 5, 0, null),
    ('Sirope simple', 'Azúcar', 1000, 0, 'Disolver 1:1 en agua caliente')
) as v(subreceta, insumo, cantidad, merma, instrucciones)
join insumos s on s.ins_descripcion = v.subreceta
join insumos i on i.ins_descripcion = v.insumo;

/* -------------------------------------------------------------------------
   RECETAS / ESCANDALLOS DEL MENÚ (cantidades netas en unidad base) - EJEMPLO
   ------------------------------------------------------------------------- */
insert into recetas (id_producto, id_insumo, rec_cantidad, rec_porcentaje_merma, rec_instrucciones)
select p.id_producto, i.id_insumo, v.cantidad, v.merma, v.instrucciones
from (values
    -- Alitas (la salsa se suma con el modificador elegido)
    ('Alitas x6', 'Alitas de pollo', 6, 0, null), ('Alitas x6', 'Zanahoria', 40, 10, 'Bastones'),
    ('Alitas x6', 'Apio', 40, 10, 'Bastones'), ('Alitas x6', 'Salsa ranch', 40, 0, null),
    ('Alitas x6', 'Papa', 150, 10, 'Papas fritas'), ('Alitas x6', 'Aceite vegetal', 40, 0, null),
    ('Alitas x12', 'Alitas de pollo', 12, 0, null), ('Alitas x12', 'Zanahoria', 60, 10, 'Bastones'),
    ('Alitas x12', 'Apio', 60, 10, 'Bastones'), ('Alitas x12', 'Salsa ranch', 60, 0, null),
    ('Alitas x12', 'Papa', 250, 10, 'Papas fritas'), ('Alitas x12', 'Aceite vegetal', 60, 0, null),
    ('Alitas x24', 'Alitas de pollo', 24, 0, null), ('Alitas x24', 'Zanahoria', 100, 10, 'Bastones'),
    ('Alitas x24', 'Apio', 100, 10, 'Bastones'), ('Alitas x24', 'Salsa ranch', 100, 0, null),
    ('Alitas x24', 'Papa', 400, 10, 'Papas fritas'), ('Alitas x24', 'Aceite vegetal', 100, 0, null),
    -- Papas especiales
    ('Salchipapa', 'Salchicha', 2, 0, null), ('Salchipapa', 'Papa', 200, 10, null), ('Salchipapa', 'Aceite vegetal', 40, 0, null),
    ('Papas Tex-Mex', 'Papa', 250, 10, null), ('Papas Tex-Mex', 'Aceite vegetal', 50, 0, null),
    ('Papas Tex-Mex', 'Carne molida de res', 80, 5, null), ('Papas Tex-Mex', 'Queso cheddar líquido', 50, 0, null),
    ('Papas Tex-Mex', 'Pico de gallo', 40, 0, null), ('Papas Tex-Mex', 'Guacamole', 40, 0, null),
    ('Papas Cheddar', 'Papa', 250, 10, null), ('Papas Cheddar', 'Aceite vegetal', 50, 0, null),
    ('Papas Cheddar', 'Queso cheddar líquido', 80, 0, null), ('Papas Cheddar', 'Tocino (bacon)', 40, 5, null),
    -- Nachos
    ('Nachos Tex-Mex', 'Totopos', 150, 0, null), ('Nachos Tex-Mex', 'Carne molida de res', 100, 5, null),
    ('Nachos Tex-Mex', 'Guacamole', 60, 0, null), ('Nachos Tex-Mex', 'Pico de gallo', 60, 0, null),
    ('Nachos Cheese', 'Totopos', 150, 0, null), ('Nachos Cheese', 'Carne molida de res', 100, 5, null),
    ('Nachos Cheese', 'Queso cheddar líquido', 80, 0, null), ('Nachos Cheese', 'Pico de gallo', 60, 0, null),
    ('Nachos Cheese', 'Mayonesa', 20, 0, null),
    -- Hamburguesas
    ('Hamburguesa Simple', 'Pan de hamburguesa', 1, 0, null), ('Hamburguesa Simple', 'Carne molida de res', 150, 5, 'Medallón'),
    ('Hamburguesa Simple', 'Lechuga', 20, 15, null), ('Hamburguesa Simple', 'Tomate', 30, 5, null),
    ('Hamburguesa Simple', 'Mayonesa', 15, 0, null), ('Hamburguesa Simple', 'Queso holandés en láminas', 1, 0, null),
    ('Hamburguesa Simple', 'Papa', 200, 10, 'Papas fritas'), ('Hamburguesa Simple', 'Aceite vegetal', 40, 0, null),
    ('Hamburguesa Cheddar', 'Pan de hamburguesa', 1, 0, null), ('Hamburguesa Cheddar', 'Carne molida de res', 150, 5, 'Medallón'),
    ('Hamburguesa Cheddar', 'Lechuga', 20, 15, null), ('Hamburguesa Cheddar', 'Tomate', 30, 5, null),
    ('Hamburguesa Cheddar', 'Mayonesa', 15, 0, null), ('Hamburguesa Cheddar', 'Queso cheddar líquido', 40, 0, null),
    ('Hamburguesa Cheddar', 'Papa', 200, 10, 'Papas fritas'), ('Hamburguesa Cheddar', 'Aceite vegetal', 40, 0, null),
    ('Hamburguesa Bacon', 'Pan de hamburguesa', 1, 0, null), ('Hamburguesa Bacon', 'Carne molida de res', 150, 5, 'Medallón'),
    ('Hamburguesa Bacon', 'Lechuga', 20, 15, null), ('Hamburguesa Bacon', 'Tomate', 30, 5, null),
    ('Hamburguesa Bacon', 'Mayonesa', 15, 0, null), ('Hamburguesa Bacon', 'Queso holandés en láminas', 1, 0, null),
    ('Hamburguesa Bacon', 'Tocino (bacon)', 40, 5, null),
    ('Hamburguesa Bacon', 'Papa', 200, 10, 'Papas fritas'), ('Hamburguesa Bacon', 'Aceite vegetal', 40, 0, null),
    ('Hamburguesa Doble', 'Pan de hamburguesa', 1, 0, null), ('Hamburguesa Doble', 'Carne molida de res', 300, 5, '2 medallones'),
    ('Hamburguesa Doble', 'Queso holandés en láminas', 2, 0, null), ('Hamburguesa Doble', 'Lechuga', 20, 15, null),
    ('Hamburguesa Doble', 'Tomate', 30, 5, null), ('Hamburguesa Doble', 'Mayonesa', 15, 0, null),
    ('Hamburguesa Doble', 'Cebolla caramelizada', 40, 0, null), ('Hamburguesa Doble', 'Salsa de champiñón', 40, 0, null),
    ('Hamburguesa Doble', 'Papa', 200, 10, 'Papas fritas'), ('Hamburguesa Doble', 'Aceite vegetal', 40, 0, null),
    -- Cortes uruguayos (papa en gramos; el aceite se suma solo si eligen "Fritas")
    ('Picaña', 'Picaña uruguaya', 250, 10, 'Término solicitado'), ('Picaña', 'Ensalada fresca', 120, 0, null),
    ('Picaña', 'Papa', 200, 10, null), ('Picaña', 'Sal', 3, 0, 'Sal parrillera'),
    ('Colita de cuadril', 'Colita de cuadril uruguaya', 250, 10, 'Término solicitado'), ('Colita de cuadril', 'Ensalada fresca', 120, 0, null),
    ('Colita de cuadril', 'Papa', 200, 10, null), ('Colita de cuadril', 'Sal', 3, 0, 'Sal parrillera'),
    ('Rib eye', 'Rib eye uruguayo', 250, 10, 'Término solicitado'), ('Rib eye', 'Ensalada fresca', 120, 0, null),
    ('Rib eye', 'Papa', 200, 10, null), ('Rib eye', 'Sal', 3, 0, 'Sal parrillera'),
    -- Parrilladas
    ('Parrillada personal', 'Filete de pollo', 120, 5, null), ('Parrillada personal', 'Chuleta de lomo de cerdo', 120, 5, null),
    ('Parrillada personal', 'Chorizo parrillero', 1, 0, null), ('Parrillada personal', 'Morcilla', 1, 0, null),
    ('Parrillada personal', 'Ensalada fresca', 120, 0, null), ('Parrillada personal', 'Papa', 200, 10, null),
    ('Parrillada personal completa', 'Filete de pollo', 120, 5, null), ('Parrillada personal completa', 'Chuleta de lomo de cerdo', 120, 5, null),
    ('Parrillada personal completa', 'Carne de res para asar', 120, 8, null),
    ('Parrillada personal completa', 'Chorizo parrillero', 1, 0, null), ('Parrillada personal completa', 'Morcilla', 1, 0, null),
    ('Parrillada personal completa', 'Ensalada fresca', 120, 0, null), ('Parrillada personal completa', 'Papa', 200, 10, null),
    ('Parrillada para dos', 'Filete de pollo', 240, 5, null), ('Parrillada para dos', 'Chuleta de lomo de cerdo', 240, 5, null),
    ('Parrillada para dos', 'Carne de res para asar', 240, 8, null),
    ('Parrillada para dos', 'Chorizo parrillero', 2, 0, null), ('Parrillada para dos', 'Morcilla', 2, 0, null),
    ('Parrillada para dos', 'Ensalada fresca', 250, 0, 'Ensalada grande'), ('Parrillada para dos', 'Papa', 400, 10, null),
    -- Asados individuales
    ('Asado de pollo', 'Filete de pollo', 200, 5, null), ('Asado de pollo', 'Chorizo parrillero', 1, 0, null),
    ('Asado de pollo', 'Ensalada fresca', 120, 0, null), ('Asado de pollo', 'Papa', 200, 10, null),
    ('Asado de carne', 'Carne de res para asar', 200, 8, null), ('Asado de carne', 'Chorizo parrillero', 1, 0, null),
    ('Asado de carne', 'Ensalada fresca', 120, 0, null), ('Asado de carne', 'Papa', 200, 10, null),
    ('Asado de cerdo', 'Chuleta de pierna de cerdo', 200, 5, null), ('Asado de cerdo', 'Chorizo parrillero', 1, 0, null),
    ('Asado de cerdo', 'Ensalada fresca', 120, 0, null), ('Asado de cerdo', 'Papa', 200, 10, null),
    -- Bebidas soft (reventa 1:1)
    ('Gaseosa', 'Gaseosa personal', 1, 0, null),
    ('Té helado', 'Té helado', 350, 0, 'Vaso con hielo'),
    ('Agua mineral', 'Agua mineral 500 ml', 1, 0, null),
    ('Agua natural', 'Agua natural 500 ml', 1, 0, null),
    -- Limonadas
    ('Limonada de coco', 'Limón', 2, 0, null), ('Limonada de coco', 'Leche de coco', 100, 0, null), ('Limonada de coco', 'Sirope simple', 40, 0, 'Licuar con hielo'),
    ('Limonada de frutilla', 'Limón', 2, 0, null), ('Limonada de frutilla', 'Frutilla', 80, 10, null), ('Limonada de frutilla', 'Sirope simple', 40, 0, 'Licuar con hielo'),
    ('Limonada de hierbabuena', 'Limón', 2, 0, null), ('Limonada de hierbabuena', 'Hierbabuena', 5, 10, null), ('Limonada de hierbabuena', 'Sirope simple', 40, 0, 'Licuar con hielo'),
    ('Limonada imperial', 'Limón', 2, 0, null), ('Limonada imperial', 'Sirope simple', 40, 0, null), ('Limonada imperial', 'Soda', 150, 0, null),
    ('Limonada clásica', 'Limón', 2, 0, null), ('Limonada clásica', 'Sirope simple', 40, 0, null),
    -- Jugos naturales
    ('Jugo de mora', 'Mora', 120, 5, null), ('Jugo de mora', 'Sirope simple', 30, 0, null),
    ('Jugo de frutilla', 'Frutilla', 120, 10, null), ('Jugo de frutilla', 'Sirope simple', 30, 0, null),
    ('Jugo de guanábana', 'Pulpa de guanábana', 120, 0, null), ('Jugo de guanábana', 'Sirope simple', 30, 0, null),
    ('Jugo de maracuyá', 'Pulpa de maracuyá', 100, 0, null), ('Jugo de maracuyá', 'Sirope simple', 30, 0, null),
    -- Cervezas: individual 1:1 y combos 1:3
    ('Pilsener litro', 'Pilsener 1L', 1, 0, null),
    ('Club litro', 'Club 1L', 1, 0, null),
    ('3 Pilsener de litro', 'Pilsener 1L', 3, 0, null),
    ('3 Club de litro', 'Club 1L', 3, 0, null),
    -- Cócteles (60 ml de destilado base)
    ('Moscow Mule', 'Vodka', 60, 0, 'Jarro de cobre con hielo'), ('Moscow Mule', 'Ginger ale', 120, 0, null),
    ('Moscow Mule', 'Limón', 1, 0, null), ('Moscow Mule', 'Sirope simple', 15, 0, null),
    ('Destornillador (Screwdriver)', 'Vodka', 60, 0, null), ('Destornillador (Screwdriver)', 'Jugo de naranja', 150, 0, null),
    ('Vodka Tonic', 'Vodka', 60, 0, null), ('Vodka Tonic', 'Agua tónica', 150, 0, null), ('Vodka Tonic', 'Limón', 0.5, 0, null),
    ('Mojito', 'Ron blanco', 60, 0, 'Macerar hierbabuena'), ('Mojito', 'Hierbabuena', 5, 10, null),
    ('Mojito', 'Limón', 1, 0, null), ('Mojito', 'Sirope simple', 20, 0, null), ('Mojito', 'Soda', 90, 0, null),
    ('Cuba Libre', 'Ron blanco', 60, 0, null), ('Cuba Libre', 'Coca-Cola', 150, 0, null), ('Cuba Libre', 'Limón', 0.5, 0, null),
    ('Piña Colada', 'Ron blanco', 60, 0, 'Licuar con hielo'), ('Piña Colada', 'Jugo de piña', 120, 0, null),
    ('Piña Colada', 'Licor de coco', 30, 0, null), ('Piña Colada', 'Crema de leche', 30, 0, null), ('Piña Colada', 'Sirope simple', 15, 0, null),
    ('Margarita', 'Tequila blanco', 60, 0, 'Shaker con hielo, borde de sal'), ('Margarita', 'Limón', 1, 0, null), ('Margarita', 'Triple sec', 30, 0, null),
    ('Tequila Sunrise', 'Tequila blanco', 60, 0, null), ('Tequila Sunrise', 'Jugo de naranja', 120, 0, null), ('Tequila Sunrise', 'Granadina', 15, 0, null),
    ('Paloma', 'Tequila blanco', 60, 0, null), ('Paloma', 'Refresco de toronja', 150, 0, null), ('Paloma', 'Limón', 0.5, 0, null),
    ('Gin Tonic', 'Gin', 60, 0, null), ('Gin Tonic', 'Agua tónica', 150, 0, null), ('Gin Tonic', 'Limón', 0.5, 0, null),
    ('Tom Collins', 'Gin', 60, 0, null), ('Tom Collins', 'Limón', 1, 0, null), ('Tom Collins', 'Sirope simple', 20, 0, null), ('Tom Collins', 'Soda', 90, 0, null),
    ('Gin Fizz', 'Gin', 60, 0, 'Shaker en seco con la clara'), ('Gin Fizz', 'Limón', 1, 0, null), ('Gin Fizz', 'Sirope simple', 20, 0, null),
    ('Gin Fizz', 'Soda', 60, 0, null), ('Gin Fizz', 'Huevo', 1, 0, 'Solo la clara'),
    ('Whisky Sour', 'Whisky', 60, 0, 'Shaker con hielo'), ('Whisky Sour', 'Limón', 1, 0, null), ('Whisky Sour', 'Sirope simple', 20, 0, null),
    ('Whisky Americano', 'Whisky', 60, 0, null), ('Whisky Americano', 'Coca-Cola', 150, 0, null),
    ('Highball', 'Whisky', 60, 0, null), ('Highball', 'Ginger ale', 150, 0, null),
    ('Padrino', 'Whisky', 45, 0, 'Vaso corto con hielo'), ('Padrino', 'Amaretto', 30, 0, null),
    -- Vinos
    ('Sangría (copa)', 'Vino tinto', 150, 0, null), ('Sangría (copa)', 'Jugo de naranja', 30, 0, null),
    ('Sangría (copa)', 'Frutilla', 20, 10, null), ('Sangría (copa)', 'Sirope simple', 15, 0, null),
    ('Jarra de sangría', 'Vino tinto', 600, 0, null), ('Jarra de sangría', 'Jugo de naranja', 120, 0, null),
    ('Jarra de sangría', 'Frutilla', 80, 10, null), ('Jarra de sangría', 'Sirope simple', 60, 0, null),
    ('Tinto de verano', 'Vino tinto', 120, 0, null), ('Tinto de verano', 'Soda', 100, 0, null), ('Tinto de verano', 'Limón', 0.5, 0, null)
) as v(producto, insumo, cantidad, merma, instrucciones)
join productos_menu p on p.pro_descripcion = v.producto
join insumos i on i.ins_descripcion = v.insumo;

-- Insumos que suma cada modificador
insert into modificadoresxinsumos (id_modificador, id_insumo, mxi_cantidad, mxi_porcentaje_merma)
select m.id_modificador, i.id_insumo, v.cantidad, 0
from (values
    ('Papas a elección', 'Fritas', 'Aceite vegetal', 40),
    ('Salsa de alitas', 'BBQ', 'Salsa BBQ', 60),
    ('Salsa de alitas', 'Jack Daniel''s', 'Salsa Jack Daniel''s', 60),
    ('Salsa de alitas', 'Honey Mustard', 'Salsa Honey Mustard', 60)
) as v(grupo, modificador, insumo, cantidad)
join grupos_modificadores g on g.gmo_nombre = v.grupo
join modificadores m on m.id_grupo = g.id_grupo and m.mod_nombre = v.modificador
join insumos i on i.ins_descripcion = v.insumo;

/* -------------------------------------------------------------------------
   INVENTARIO INICIAL (EJEMPLO) - un lote por insumo básico
   GR: 20 kg | ML: 10 litros | UNI: 100 unidades.
   Las sub-recetas se producen con sp_produccion_crear / sp_produccion_aprobar.
   ------------------------------------------------------------------------- */
select fn_crear_lote(
    i.id_insumo, 'INI',
    case i.id_um_base when 'GR' then 20000 when 'ML' then 10000 else 100 end,
    i.ins_costo_promedio,
    case when i.ins_es_perecedero then fn_hoy() + coalesce(i.ins_dias_vida_util, 7) end)
from insumos i
where not i.ins_es_subreceta
order by i.id_insumo;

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
