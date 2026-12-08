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
