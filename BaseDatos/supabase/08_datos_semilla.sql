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
