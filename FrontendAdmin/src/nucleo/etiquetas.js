/* =========================================================================
   DOMUS FUEGO ERP · Módulos, etiquetas y reglas de presentación
   - Organiza las 53 tablas en 8 módulos.
   - Da nombres claros a cada tabla y columna (el esquema técnico viene de
     esquema.js, generado desde la base de datos).
   - Reglas que involucran varias columnas (las mismas CHECK de PostgreSQL)
     y formatos de datos del negocio (cédula, RUC, teléfono, correo…).
   ========================================================================= */
import DF from './df.js';

/* ------------------------------ MÓDULOS ------------------------------
   tablas: las que salen en el menú (cabeceras y catálogos).
   detalles: líneas que se manejan dentro de su cabecera (la factura con sus
   productos, la receta dentro del plato…). No salen en el menú, pero tienen
   ruta propia y la API las sigue sirviendo. */
DF.modulos = [
  { id: 'ventas', nombre: 'Ventas', icono: 'shopping-cart', tablas: ['facturas', 'comandas', 'reservas', 'clientes'], detalles: ['proxfac', 'proxfacxmod', 'proxcom'] },
  { id: 'menu', nombre: 'Menú y recetas', icono: 'utensils', tablas: ['productos_menu', 'grupos_modificadores', 'modificadores'], detalles: ['recetas', 'productosxgrupos', 'modificadoresxinsumos'] },
  { id: 'inventario', nombre: 'Inventario', icono: 'package', tablas: ['insumos', 'lotes_insumos', 'movimientos_inventario', 'ajustes', 'producciones'], detalles: ['insxaju', 'recetas_subreceta', 'conversiones_um'] },
  { id: 'compras', nombre: 'Compras', icono: 'truck', tablas: ['compras', 'recepciones', 'proveedores'], detalles: ['insxoc', 'insxrec', 'insxprv'] },
  { id: 'talento', nombre: 'Talento humano', icono: 'users', tablas: ['empleados', 'departamentos', 'cargos', 'pagos', 'bonificaciones', 'descuentos'], detalles: ['cargosxempleado', 'cargas', 'pagxemp', 'bonxempxpag', 'desxempxpag'] },
  { id: 'contabilidad', nombre: 'Contabilidad', icono: 'calculator', tablas: ['asientos', 'cuentas', 'tipo_cuenta', 'centros_costos', 'bancos'], detalles: ['ctaxasi'] },
  { id: 'seguridad', nombre: 'Seguridad', icono: 'shield', tablas: ['usuarios', 'roles', 'permisos', 'log_auditoria'], detalles: ['usuariosxroles', 'rolesxpermisos'] },
  { id: 'catalogos', nombre: 'Configuración', icono: 'settings', tablas: ['categorias', 'unidades_medida', 'ciudades', 'parametros'] },
];

/** Todas las tablas de un módulo: las del menú y sus detalles. */
DF.todasDe = (m) => [...m.tablas, ...(m.detalles || [])];

/* ------------------------------ TABLAS ------------------------------
   t: título · s: singular · d: descripción · lista: columnas del listado
   detalle: tablas hijas que se muestran dentro del registro. Opciones:
     enlace [[hija, padre]] si la hija apunta dos veces al padre o a otra tabla,
     si: columna booleana del padre que debe estar activa para mostrarla,
     no: columna booleana del padre que debe estar apagada para mostrarla,
     consulta: solo lectura (sin botón de agregar).                        */
DF.tablas = {
  facturas: { t: 'Facturas', s: 'factura', d: 'La cuenta de cada mesa: se abre al atender, se envía a cocina y barra por rondas (comandas) y se cobra al final con factura o consumidor final.', lista: ['id_factura', 'fac_descripcion', 'fac_fecha', 'id_cliente', 'fac_formapago', 'fac_total', 'estado_fac'], detalle: [{ t: 'proxfac', titulo: 'Productos' }, { t: 'proxfacxmod', titulo: 'Opciones elegidas', enlace: [['id_factura', 'id_factura']], consulta: true }] },
  proxfac: { t: 'Detalle de facturas', s: 'línea de factura', d: 'Productos vendidos en cada factura.', lista: ['id_factura', 'pxf_linea', 'id_producto', 'pxf_cantidad', 'pxf_precio', 'pxf_subtotal', 'estado_pxf'] },
  proxfacxmod: { t: 'Modificadores vendidos', s: 'modificador vendido', d: 'Opciones elegidas en cada línea de factura (papas, salsa, término…).', lista: ['id_factura', 'pxf_linea', 'id_modificador', 'pfm_precio_extra'] },
  comandas: { t: 'Comandas', s: 'comanda', d: 'Órdenes de preparación para cocina y barra. Cada envío de una cuenta crea una comanda por área.', lista: ['id_comanda', 'com_descripcion', 'com_fechahora', 'id_factura', 'com_area', 'com_num_produc', 'estado_com'], detalle: [{ t: 'proxcom', titulo: 'Productos a preparar' }] },
  proxcom: { t: 'Detalle de comandas', s: 'línea de comanda', d: 'Productos que debe preparar cocina o barra.', lista: ['id_comanda', 'pxf_linea', 'id_producto', 'pxc_cantidad', 'pxc_qty_entregada', 'estado_pxc'] },
  reservas: { t: 'Reservas', s: 'reserva', d: 'Agenda de reservas recibidas por la web, teléfono o en el local.', lista: ['id_reserva', 'res_fecha', 'res_hora', 'res_nombre_contacto', 'res_num_personas', 'res_origen', 'estado_res'] },
  clientes: { t: 'Clientes', s: 'cliente', d: 'Datos de facturación de los clientes.', lista: ['cli_nombre', 'cli_ruc_ced', 'cli_celular', 'id_ciudad', 'estado_cli'] },

  productos_menu: { t: 'Platos y bebidas', s: 'producto', d: 'Lo que se vende en la carta: precio de venta, cuánto cuesta prepararlo y dónde se prepara.', lista: ['pro_descripcion', 'id_categoria', 'pro_precio_venta', 'pro_costo_receta', 'pro_area_preparacion', 'estado_prod'], detalle: [{ t: 'recetas', titulo: 'Receta (escandallo)' }, { t: 'productosxgrupos', titulo: 'Grupos de opciones' }] },
  recetas: { t: 'Recetas', s: 'ingrediente de receta', d: 'Lo que lleva cada plato o bebida al servir una porción. El desperdicio es lo que se pierde al pelar, limpiar o cocinar: por eso de bodega sale un poco más.', lista: ['id_producto', 'id_insumo', 'rec_cantidad', 'rec_porcentaje_merma'], agrupar: 'id_producto' },
  grupos_modificadores: { t: 'Grupos de opciones', s: 'grupo de opciones', d: 'Ej.: "Papas a elección" o "Término de la carne", con cuántas opciones se eligen.', lista: ['gmo_nombre', 'gmo_min_seleccion', 'gmo_max_seleccion', 'estado_gmo'], detalle: [{ t: 'modificadores', titulo: 'Opciones' }] },
  modificadores: { t: 'Opciones (modificadores)', s: 'opción', d: 'Cada opción de un grupo y su precio extra.', lista: ['mod_nombre', 'id_grupo', 'mod_precio_extra', 'mod_orden', 'estado_mod'], detalle: [{ t: 'modificadoresxinsumos', titulo: 'Insumos que consume' }] },
  productosxgrupos: { t: 'Opciones por producto', s: 'grupo del producto', d: 'Qué grupos de opciones ofrece cada producto.', lista: ['id_producto', 'id_grupo', 'pxg_orden'] },
  modificadoresxinsumos: { t: 'Insumos por opción', s: 'insumo de la opción', d: 'Insumos extra que consume una opción (ej. "Fritas" usa aceite).', lista: ['id_modificador', 'id_insumo', 'mxi_cantidad', 'mxi_porcentaje_merma'], agrupar: 'id_modificador' },

  insumos: { t: 'Insumos', s: 'insumo', d: 'Materia prima y sub-recetas. El costo es lo que nos cobra el proveedor (por kilo, litro o unidad); el stock y el costo se actualizan solos con cada compra.', lista: ['ins_descripcion', 'id_categoria', 'id_um_base', 'ins_stock_actual', 'ins_stock_minimo', 'ins_costo_promedio', 'estado_ins'], detalle: [{ t: 'lotes_insumos', titulo: 'Lotes' }, { t: 'recetas_subreceta', titulo: 'Ingredientes de una tanda', enlace: [['id_subreceta', 'id_insumo']], si: 'ins_es_subreceta' }, { t: 'recetas', titulo: 'Se usa en estos platos', consulta: true }, { t: 'conversiones_um', titulo: 'Conversiones de unidad' }, { t: 'insxprv', titulo: 'Proveedores que lo venden', no: 'ins_es_subreceta' }] },
  lotes_insumos: { t: 'Lotes', s: 'lote', d: 'Cada ingreso de inventario con su caducidad (salidas por FEFO: primero el que vence antes).', lista: ['id_lote', 'id_insumo', 'lot_origen', 'lot_fecha_ingreso', 'lot_fecha_caducidad', 'lot_qty_disponible', 'estado_lot'],
    // Opción extra del filtro de estado: ya vencieron pero siguen activos con saldo (hay que darlos de baja con un ajuste).
    estadosExtra: [{ v: 'VEN', t: 'Vencidos por dar de baja', filtros: { vencidos: 'true' } }] },
  movimientos_inventario: { t: 'Kárdex', s: 'movimiento', d: 'El registro de todo lo que entra y sale de bodega: compras, inventario inicial, ventas, producción y ajustes. Cada línea dice cuánto se movió y a qué costo. Solo lectura.', lista: ['mov_fechahora', 'mov_tipo', 'id_insumo', 'id_lote', 'mov_documento', 'mov_cantidad', 'mov_costo_unitario'] },
  ajustes: { t: 'Ajustes de inventario', s: 'ajuste', d: 'Mermas, caducidades, daños o diferencias de conteo. Se aprueban o anulan.', lista: ['id_ajuste', 'aju_fechahora', 'aju_descripcion', 'id_empleado', 'aju_num_produc', 'estado_aju'], detalle: [{ t: 'insxaju', titulo: 'Lotes ajustados' }] },
  insxaju: { t: 'Detalle de ajustes', s: 'línea de ajuste', d: 'Lotes afectados en cada ajuste.', lista: ['id_ajuste', 'id_lote', 'id_insumo', 'ixa_cantidad', 'ixa_tipo_motivo', 'estado_ixa'] },
  producciones: { t: 'Producción interna', s: 'producción', d: 'Preparación de sub-recetas (guacamole, sirope…). Al aprobar se descuentan ingredientes y se crea el lote.', lista: ['id_produccion', 'prd_fechahora', 'id_insumo', 'prd_cantidad', 'prd_costo_total', 'estado_prd'] },
  recetas_subreceta: { t: 'Recetas de sub-recetas', s: 'ingrediente', d: 'Ingredientes para una tanda de cada sub-receta.', lista: ['id_subreceta', 'id_insumo', 'rsu_cantidad', 'rsu_porcentaje_merma'], agrupar: 'id_subreceta' },
  conversiones_um: { t: 'Conversiones de unidad', s: 'conversión', d: 'Ej.: 1 botella de tequila = 750 ml; 1 kg de picaña = 1000 g.', lista: ['id_insumo', 'id_um_origen', 'factor_conversion', 'id_um_destino'] },

  compras: { t: 'Órdenes de compra', s: 'orden de compra', d: 'Pedidos a proveedores. Al aprobar se crea la recepción para bodega y el asiento contable.', lista: ['id_compra', 'oc_fecha', 'id_proveedor', 'oc_fechaentrega', 'oc_total', 'estado_oc'], detalle: [{ t: 'insxoc', titulo: 'Insumos pedidos' }] },
  insxoc: { t: 'Detalle de compras', s: 'insumo de la orden', d: 'Insumos de cada orden de compra.', lista: ['id_compra', 'id_insumo', 'id_um_compra', 'ixo_cantidad', 'ixo_valor', 'ixo_subtotal', 'estado_ixo'] },
  recepciones: { t: 'Recepciones', s: 'recepción', d: 'Bodega registra lo recibido, el lote del proveedor y la caducidad.', lista: ['id_recibo', 'rec_fechahora', 'id_compra', 'rec_descripcion', 'rec_num_produc', 'estado_rec'], detalle: [{ t: 'insxrec', titulo: 'Insumos a recibir' }] },
  insxrec: { t: 'Detalle de recepciones', s: 'insumo recibido', d: 'Cantidades recibidas por insumo.', lista: ['id_recibo', 'id_insumo', 'ixr_cantidad', 'ixr_qty_recibida', 'ixr_fecha_caducidad', 'estado_ixr'] },
  proveedores: { t: 'Proveedores', s: 'proveedor', d: 'Empresas a las que se compra. Cada una tiene su lista de insumos: la orden de compra solo acepta esos.', lista: ['prv_nombre', 'prv_ruc_ced', 'prv_celular', 'id_ciudad', 'estado_prv'], detalle: [{ t: 'insxprv', titulo: 'Insumos que ofrece' }] },
  insxprv: { t: 'Insumos por proveedor', s: 'insumo', d: 'Qué insumos vende cada proveedor.', lista: ['id_proveedor', 'id_insumo'] },

  empleados: { t: 'Empleados', s: 'empleado', d: 'Personal del restaurante.', lista: ['emp_apellido1', 'emp_nombre1', 'emp_cedula', 'id_departamento', 'emp_celular', 'estado_emp'], detalle: [{ t: 'cargosxempleado', titulo: 'Cargos' }, { t: 'cargas', titulo: 'Cargas familiares' }] },
  departamentos: { t: 'Departamentos', s: 'departamento', d: 'Áreas del restaurante y su responsable.', lista: ['dep_nombre', 'id_empleado', 'dep_telefono', 'estado_dep'] },
  cargos: { t: 'Cargos', s: 'cargo', d: 'Puestos de trabajo.', lista: ['cgo_descripcion', 'estado_cgo'] },
  cargosxempleado: { t: 'Cargos por empleado', s: 'asignación de cargo', d: 'Historial de cargos de cada empleado.', lista: ['id_empleado', 'id_cargo', 'cxe_fecha_inicio', 'cxe_fecha_fin', 'estado_cxe'] },
  cargas: { t: 'Cargas familiares', s: 'carga familiar', d: 'Dependientes de cada empleado.', lista: ['car_apellido1', 'car_nombre1', 'id_empleado', 'car_parentesco', 'estado_car'] },
  pagos: { t: 'Roles de pago', s: 'rol de pago', d: 'Nómina por periodo. Genera, revisa y aprueba.', lista: ['id_pago', 'pag_descripcion', 'pag_fecha_inicio', 'pag_fecha_fin', 'estado_pag'], detalle: [{ t: 'pagxemp', titulo: 'Empleados en la nómina' }, { t: 'bonxempxpag', titulo: 'Bonificaciones' }, { t: 'desxempxpag', titulo: 'Descuentos' }] },
  pagxemp: { t: 'Nómina por empleado', s: 'pago a empleado', d: 'Sueldo, bonificaciones, descuentos y neto de cada empleado.', lista: ['id_pago', 'id_empleado', 'pxe_sueldo', 'pxe_bonificaciones', 'pxe_descuentos', 'pxe_valor_neto', 'estado_pxe'] },
  bonificaciones: { t: 'Tipos de bonificación', s: 'bonificación', d: 'Catálogo de bonificaciones y su valor sugerido.', lista: ['bon_descripcion', 'bon_valor', 'estado_bon'] },
  bonxempxpag: { t: 'Bonificaciones en nómina', s: 'bonificación asignada', d: 'Bonificaciones aplicadas a cada empleado en un rol de pagos.', lista: ['id_pago', 'id_empleado', 'id_bonificacion', 'bxe_fecha', 'bxe_valor', 'estado_bxe'] },
  descuentos: { t: 'Tipos de descuento', s: 'descuento', d: 'Catálogo de descuentos (IESS, anticipos…).', lista: ['des_descripcion', 'des_valor', 'estado_des'] },
  desxempxpag: { t: 'Descuentos en nómina', s: 'descuento asignado', d: 'Descuentos aplicados a cada empleado en un rol de pagos.', lista: ['id_pago', 'id_empleado', 'id_descuento', 'dxe_fecha', 'dxe_valor', 'estado_dxe'] },

  asientos: { t: 'Asientos contables', s: 'asiento', d: 'Libro diario. Los automáticos vienen de compras, ventas, ajustes y nómina.', lista: ['id_asiento', 'asi_fechahora', 'asi_descripcion', 'asi_origen', 'asi_total_debe', 'asi_total_haber', 'estado_asi'], detalle: [{ t: 'ctaxasi', titulo: 'Movimientos' }] },
  ctaxasi: { t: 'Detalle de asientos', s: 'línea contable', d: 'Cuentas afectadas en cada asiento.', lista: ['id_asiento', 'cxa_linea', 'id_cuenta', 'id_centrocosto', 'cxa_debe', 'cxa_haber', 'estado_cxa'] },
  cuentas: { t: 'Plan de cuentas', s: 'cuenta', d: 'Cuentas contables. Solo las de detalle reciben asientos.', lista: ['id_cuenta', 'cue_descripcion', 'cue_tipo', 'cue_es_detalle', 'estado_cue'] },
  tipo_cuenta: { t: 'Tipos de cuenta', s: 'tipo de cuenta', d: 'Activo, pasivo, patrimonio, ingresos, gastos…', lista: ['id_tipo_cta', 'tip_descripcion'] },
  centros_costos: { t: 'Centros de costo', s: 'centro de costo', d: 'Agrupan gastos por área y su presupuesto mensual.', lista: ['cco_nombre', 'id_departamento', 'cco_presupuestomensual', 'estado_cco'] },
  bancos: { t: 'Bancos', s: 'banco', d: 'Instituciones financieras.', lista: ['ban_nombre', 'estado_ban'] },

  usuarios: { t: 'Usuarios', s: 'usuario', d: 'Accesos al sistema. Cada usuario es un empleado con uno o más roles.', lista: ['usr_username', 'id_empleado', 'usr_ultimoacceso', 'usr_intentosfallidos', 'estado_usr'], detalle: [{ t: 'usuariosxroles', titulo: 'Roles asignados' }] },
  roles: { t: 'Roles', s: 'rol', d: 'Perfiles de acceso. ADMINISTRADOR tiene acceso total.', lista: ['rol_nombre', 'rol_descripcion', 'estado_rol'], detalle: [{ t: 'rolesxpermisos', titulo: 'Permisos del rol' }, { t: 'usuariosxroles', titulo: 'Usuarios con este rol' }] },
  usuariosxroles: { t: 'Roles por usuario', s: 'asignación de rol', d: 'Qué roles tiene cada usuario.', lista: ['id_usuario', 'id_rol', 'estado_uxr'] },
  permisos: { t: 'Permisos', s: 'permiso', d: 'Acciones que se pueden conceder por módulo.', lista: ['prm_modulo', 'prm_accion', 'prm_descripcion', 'estado_prm'] },
  rolesxpermisos: { t: 'Permisos por rol', s: 'asignación de permiso', d: 'Qué permisos tiene cada rol.', lista: ['id_rol', 'id_permiso', 'estado_rxp'] },
  log_auditoria: { t: 'Auditoría', s: 'evento', d: 'Bitácora de todo lo que se crea, modifica, aprueba o anula, y de los ingresos al sistema.', lista: ['log_fechahora', 'id_usuario', 'log_accion', 'log_tablaafectada', 'log_ip'] },

  categorias: { t: 'Categorías', s: 'categoría', d: 'Categorías de la carta (menú) y de los insumos.', lista: ['cat_nombre', 'cat_tipo', 'cat_orden', 'cat_food_cost_objetivo', 'estado_cat'] },
  unidades_medida: { t: 'Unidades de medida', s: 'unidad de medida', d: 'Gramos, mililitros, unidades, botellas…', lista: ['id_unidad_medida', 'um_descripcion', 'um_tipo'] },
  ciudades: { t: 'Ciudades', s: 'ciudad', d: 'Ciudades de clientes y proveedores.', lista: ['id_ciudad', 'ciu_descripcion', 'ciu_provincia', 'ciu_region'] },
  parametros: { t: 'Parámetros del sistema', s: 'parámetro', d: 'IVA, cuentas de los asientos automáticos, reglas de reservas…', lista: ['par_clave', 'par_valor', 'par_descripcion'] },
};

/* ------------------------------ COLUMNAS ------------------------------ */
const COLUMNAS = {
  // Identificadores
  id_factura: 'Factura', id_comanda: 'Comanda', id_reserva: 'Reserva', id_cliente: 'Cliente', id_producto: 'Producto',
  id_modificador: 'Opción', id_grupo: 'Grupo de opciones', id_receta: 'Código', id_insumo: 'Insumo', id_lote: 'Lote',
  id_movimiento: 'Movimiento', id_ajuste: 'Ajuste', id_produccion: 'Producción', id_receta_sub: 'Código', id_subreceta: 'Sub-receta',
  id_conversion: 'Código', id_compra: 'Orden de compra', id_recibo: 'Recepción', id_proveedor: 'Proveedor', id_empleado: 'Empleado',
  id_departamento: 'Departamento', id_cargo: 'Cargo', id_carga: 'Código', id_pago: 'Rol de pagos', id_bonificacion: 'Bonificación',
  id_descuento: 'Descuento', id_asiento: 'Asiento', id_cuenta: 'Cuenta', id_tipo_cta: 'Código', id_centrocosto: 'Centro de costo',
  id_banco: 'Código', id_usuario: 'Usuario', id_rol: 'Rol', id_permiso: 'Permiso', id_log: 'Evento', id_categoria: 'Categoría',
  id_unidad_medida: 'Código', id_ciudad: 'Ciudad', id_um_base: 'Unidad base', id_um_compra: 'Unidad de compra',
  id_um_origen: 'Unidad de origen', id_um_destino: 'Unidad de destino', user_id: 'Registrado por', auth_uid: 'ID de Supabase Auth',
  // Ventas
  fac_descripcion: 'Mesa o referencia', fac_fecha: 'Fecha', fac_subtotal: 'Subtotal', fac_descuento: 'Descuento', fac_iva: 'IVA',
  fac_formapago: 'Forma de pago', fac_total: 'Total', fac_costo_total: 'Costo de lo vendido',
  pxf_linea: 'Línea', pxf_cantidad: 'Cantidad', pxf_precio: 'Precio unitario', pxf_subtotal: 'Subtotal', pxf_observacion: 'Observación', pxf_costo: 'Costo',
  pfm_precio_extra: 'Precio extra', com_area: 'Área', com_descripcion: 'Descripción', com_fechahora: 'Fecha y hora',
  com_fecha_despacho: 'Despachada', com_num_produc: 'Productos', pxc_cantidad: 'Cantidad', pxc_qty_entregada: 'Entregada', pxc_motivo: 'Motivo',
  res_nombre_contacto: 'Nombre de contacto', res_telefono: 'Teléfono', res_mail: 'Correo', res_fecha: 'Fecha', res_hora: 'Hora',
  res_num_personas: 'Personas', res_ocasion: 'Ocasión', res_observaciones: 'Observaciones', res_origen: 'Origen',
  res_fecha_registro: 'Registrada el', res_motivo_cancelacion: 'Motivo de cancelación',
  cli_nombre: 'Nombre o razón social', cli_ruc_ced: 'RUC o cédula', cli_telefono: 'Teléfono fijo', cli_mail: 'Correo',
  cli_celular: 'Celular', cli_direccion: 'Dirección', cli_montomaxcredito: 'Crédito máximo', cli_descuento: 'Descuento (%)',
  // Menú
  pro_descripcion: 'Nombre', pro_detalle: 'Descripción en la carta', pro_porcion: 'Porción', pro_costo_receta: 'Costo de receta',
  pro_precio_venta: 'Precio de venta', pro_requiere_preparacion: 'Requiere preparación', pro_area_preparacion: 'Área de preparación',
  pro_imagen_url: 'Imagen (URL)', pro_visible_web: 'Mostrar en la carta web', pro_orden: 'Orden en la carta',
  rec_cantidad: 'Cantidad por porción', rec_porcentaje_merma: 'Desperdicio', rec_instrucciones: 'Instrucciones',
  gmo_nombre: 'Nombre del grupo', gmo_min_seleccion: 'Mínimo a elegir', gmo_max_seleccion: 'Máximo a elegir',
  mod_nombre: 'Nombre', mod_precio_extra: 'Precio extra', mod_orden: 'Orden', pxg_orden: 'Orden',
  mxi_cantidad: 'Cantidad', mxi_porcentaje_merma: 'Desperdicio',
  // Inventario
  ins_descripcion: 'Nombre', ins_costo_promedio: 'Costo', ins_stock_minimo: 'Stock mínimo', ins_stock_actual: 'Stock actual',
  ins_es_perecedero: 'Es perecedero', ins_es_subreceta: 'Es sub-receta', ins_rendimiento_receta: 'Rendimiento por tanda',
  ins_dias_vida_util: 'Vida útil (días)', factor_conversion: 'Equivale a',
  lot_origen: 'Origen', lot_codigo_proveedor: 'Código de lote del empaque', lot_fecha_ingreso: 'Ingreso', lot_fecha_caducidad: 'Caducidad',
  lot_qty_inicial: 'Cantidad inicial', lot_qty_disponible: 'Disponible', lot_costo_unitario: 'Costo',
  aju_descripcion: 'Descripción', aju_fechahora: 'Fecha y hora', aju_num_produc: 'Lotes',
  ixa_cantidad: 'Cantidad (+/−)', ixa_qty_ajustada: 'Saldo después', ixa_tipo_motivo: 'Motivo', ixa_observacion: 'Observación',
  mov_fechahora: 'Fecha y hora', mov_tipo: 'Tipo', mov_documento: 'Documento', mov_cantidad: 'Cantidad', mov_costo_unitario: 'Costo',
  prd_cantidad: 'Cantidad', prd_fechahora: 'Fecha y hora', prd_fecha_caducidad: 'Caducidad', prd_costo_total: 'Costo total', prd_observacion: 'Observación',
  rsu_cantidad: 'Cantidad', rsu_porcentaje_merma: 'Desperdicio', rsu_instrucciones: 'Instrucciones',
  // Compras
  oc_fecha: 'Fecha', oc_fechaentrega: 'Entrega esperada', oc_subtotal: 'Subtotal', oc_iva: 'IVA', oc_total: 'Total',
  ixo_cantidad: 'Cantidad', ixo_valor: 'Valor unitario', ixo_subtotal: 'Subtotal',
  rec_descripcion: 'Descripción', rec_fechahora: 'Fecha y hora', rec_num_produc: 'Insumos',
  ixr_cantidad: 'Solicitado', ixr_qty_recibida: 'Recibido', ixr_lote_proveedor: 'Código de lote del empaque', ixr_fecha_caducidad: 'Caducidad', ixr_motivo: 'Motivo de diferencia',
  prv_nombre: 'Nombre o razón social', prv_ruc_ced: 'RUC o cédula', prv_telefono: 'Teléfono fijo', prv_mail: 'Correo',
  prv_celular: 'Celular', prv_direccion: 'Dirección',
  // Talento humano
  dep_nombre: 'Nombre', dep_telefono: 'Teléfono', dep_mail: 'Correo', cgo_descripcion: 'Nombre del cargo',
  emp_cedula: 'Cédula', emp_apellido1: 'Primer apellido', emp_apellido2: 'Segundo apellido', emp_nombre1: 'Primer nombre',
  emp_nombre2: 'Segundo nombre', emp_sexo: 'Sexo', emp_fechanacimiento: 'Fecha de nacimiento', emp_sueldo: 'Sueldo',
  emp_direccion: 'Dirección', emp_telefono: 'Teléfono fijo', emp_celular: 'Celular', emp_fotografia: 'Fotografía (URL)', emp_mail: 'Correo',
  cxe_fecha_inicio: 'Desde', cxe_fecha_fin: 'Hasta',
  car_cedula: 'Cédula', car_apellido1: 'Primer apellido', car_apellido2: 'Segundo apellido', car_nombre1: 'Primer nombre',
  car_nombre2: 'Segundo nombre', car_sexo: 'Sexo', car_fechanacimiento: 'Fecha de nacimiento', car_parentesco: 'Parentesco',
  car_estadocivil: 'Estado civil', car_dependencia: 'Dependencia',
  pag_descripcion: 'Descripción', pag_fecha_inicio: 'Desde', pag_fecha_fin: 'Hasta',
  pxe_sueldo: 'Sueldo', pxe_bonificaciones: 'Bonificaciones', pxe_descuentos: 'Descuentos', pxe_valor_neto: 'Neto a pagar',
  bon_descripcion: 'Nombre', bon_valor: 'Valor sugerido', bxe_fecha: 'Fecha', bxe_valor: 'Valor',
  des_descripcion: 'Nombre', des_valor: 'Valor sugerido', dxe_fecha: 'Fecha', dxe_valor: 'Valor',
  // Contabilidad
  ban_nombre: 'Nombre', cco_nombre: 'Nombre', cco_presupuestomensual: 'Presupuesto mensual', tip_descripcion: 'Descripción',
  cue_descripcion: 'Nombre', cue_tipo: 'Tipo', cue_es_detalle: 'Recibe asientos',
  asi_descripcion: 'Descripción', asi_total_debe: 'Total debe', asi_total_haber: 'Total haber', asi_fechahora: 'Fecha y hora',
  asi_origen: 'Origen', asi_documento: 'Documento', cxa_linea: 'Línea', cxa_debe: 'Debe', cxa_haber: 'Haber',
  // Seguridad
  usr_username: 'Usuario', usr_intentosfallidos: 'Intentos fallidos', usr_ultimoacceso: 'Último acceso',
  usr_requierecambioclave: 'Debe cambiar la clave', usr_fechacambioclave: 'Último cambio de clave',
  rol_nombre: 'Nombre', rol_descripcion: 'Descripción', prm_modulo: 'Módulo', prm_accion: 'Acción', prm_descripcion: 'Descripción',
  log_fechahora: 'Fecha y hora', log_tablaafectada: 'Tabla', log_accion: 'Acción', log_ip: 'IP',
  log_valoranterior: 'Valor anterior', log_valornuevo: 'Valor nuevo',
  // Configuración
  cat_nombre: 'Nombre', cat_tipo: 'Tipo', cat_descripcion: 'Descripción', cat_food_cost_objetivo: 'Food cost objetivo', cat_orden: 'Orden',
  um_descripcion: 'Nombre', um_tipo: 'Tipo', ciu_descripcion: 'Nombre', ciu_provincia: 'Provincia', ciu_region: 'Región',
  par_clave: 'Clave', par_valor: 'Valor', par_descripcion: 'Descripción',
};
const MESES = ['inicial', 'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre', 'cierre'];

DF.etiqueta = function (col) {
  if (COLUMNAS[col]) return COLUMNAS[col];
  if (/^estado_/.test(col)) return 'Estado';
  const m = /^cue_(debe|haber)(\d\d)$/.exec(col);
  if (m) return `${m[1] === 'debe' ? 'Debe' : 'Haber'} ${MESES[Number(m[2])]}`;
  return col.replace(/^[a-z]{2,4}_/, '').replace(/_/g, ' ').replace(/^./, (c) => c.toUpperCase());
};

/* Ayudas cortas bajo algunos campos */
DF.ayudas = {
  ixr_lote_proveedor: 'El código que viene impreso en la caja o funda (ej. L2412-B). Déjalo vacío si no trae. El lote propio de bodega se genera solo.',
  lot_codigo_proveedor: 'El código impreso en el empaque del proveedor. Sirve para ubicar el lote si el proveedor avisa de un problema.',
  factor_conversion: 'Cuántas unidades de destino tiene 1 unidad de origen. Ej.: 1 KG = 1000 GR.',
  ins_rendimiento_receta: 'Solo para sub-recetas: cuánto produce una tanda, en la unidad base.',
  cat_food_cost_objetivo: 'Proporción entre 0 y 1. Ej.: 0.30 = 30 %.',
  pro_imagen_url: 'Opcional. Dirección https de la foto, o déjalo vacío para usar la foto de la carta.',
  emp_fotografia: 'Opcional. Dirección https de la foto.',
  pro_visible_web: 'Si está activo, el plato aparece en la carta de la página web. Apágalo para esconder algo que se acabó o aún no se vende.',
  rec_cantidad: 'Cuánto lleva una porción, en la unidad del insumo (gramos, mililitros o unidades).',
  rec_porcentaje_merma: 'Porcentaje que se pierde al pelar, limpiar o cocinar. Con 10 %, para servir 40 g salen 44 g de bodega. Déjalo en 0 si no se pierde nada.',
  mxi_porcentaje_merma: 'Porcentaje que se pierde al preparar. Déjalo en 0 si no se pierde nada.',
  rsu_porcentaje_merma: 'Porcentaje que se pierde al preparar. Déjalo en 0 si no se pierde nada.',
  lot_costo_unitario: 'Por gramo, mililitro o unidad (la unidad base del insumo). Ej.: si el kilo cuesta $24, escribe 0.024.',
  ixa_cantidad: 'Negativa para salidas (merma, daño, robo). Positiva solo para sobrantes de conteo.',
  gmo_min_seleccion: '0 = opcional.',
  usr_requierecambioclave: 'Si está activo, el usuario deberá cambiar su clave al ingresar.',
  cue_es_detalle: 'Solo las cuentas de detalle pueden recibir movimientos.',
  par_valor: 'Cambia este valor con cuidado: afecta los procesos automáticos. El IVA va como proporción: 0.15 = 15 %; lo ya aprobado conserva su IVA.',
};

/* ------------------------------ ESTADOS ------------------------------
   Texto + tono (el color nunca es la única señal)                      */
DF.estados = {
  ACT: ['Activo', 'ok'], INA: ['Inactivo', 'neutro'], ABI: ['Abierto', 'aviso'], APR: ['Aprobado', 'ok'], ANU: ['Anulado', 'peligro'],
  PEN: ['Pendiente', 'aviso'], ERR: ['Con error', 'peligro'], REC: ['Recibido', 'ok'], ENT: ['Entregado', 'ok'], CAN: ['Cancelado', 'neutro'],
  PRE: ['En preparación', 'info'], AGO: ['Agotado', 'neutro'], CAD: ['Caducado', 'peligro'], CNF: ['Confirmada', 'info'],
  ASI: ['Asistió', 'ok'], NAS: ['No asistió', 'peligro'], BLO: ['Bloqueado', 'peligro'], CER: ['Cerrada', 'neutro'], EXP: ['Expirada', 'neutro'],
};
/* Estados con otro significado en una columna concreta. */
DF.estadosColumna = {
  estado_pxf: { ABI: ['Por enviar', 'aviso'], APR: ['Enviado', 'ok'], ANU: ['Anulado', 'peligro'] },
};
DF.estado = (col, codigo) => {
  const c = String(codigo ?? '').trim();
  return DF.estadosColumna[col]?.[c] || DF.estados[c] || [c, 'neutro'];
};

/* Textos de los códigos de otras listas (CHECK de la base) */
DF.valores = {
  car_sexo: { M: 'Masculino', F: 'Femenino', H: 'Otro' }, emp_sexo: { M: 'Masculino', F: 'Femenino', H: 'Otro' },
  cat_tipo: { MEN: 'Menú', INS: 'Insumos' },
  com_area: { COC: 'Cocina', BAR: 'Barra' },
  pro_area_preparacion: { COC: 'Cocina', BAR: 'Barra', NIN: 'Ninguna' },
  res_origen: { WEB: 'Web', TEL: 'Teléfono', LOC: 'En el local' },
  fac_formapago: { EFECTIVO: 'Efectivo', TARJETA: 'Tarjeta', TRANSFERENCIA: 'Transferencia', CREDITO: 'Crédito' },
  lot_origen: { REC: 'Recepción', PRD: 'Producción', INI: 'Inventario inicial', AJU: 'Ajuste' },
  mov_tipo: { INI: 'Inicial', REC: 'Recepción', VEN: 'Venta', AJU: 'Ajuste', PRC: 'Consumo producción', PRP: 'Producción' },
  asi_origen: { MAN: 'Manual', COM: 'Compras', VEN: 'Ventas', AJU: 'Ajustes', NOM: 'Nómina' },
  um_tipo: { MASA: 'Masa', VOLUMEN: 'Volumen', UNIDAD: 'Unidad', EMPAQUE: 'Empaque' },
  ixa_tipo_motivo: { CADUCIDAD: 'Caducidad', MERMA_COCINA: 'Merma en cocina', MERMA_PORCIONAMIENTO: 'Merma de porcionamiento', 'DAÑO': 'Daño', ROBO: 'Robo', CONTEO: 'Diferencia de conteo' },
  log_accion: { INSERT: 'Creó', UPDATE: 'Modificó', DELETE: 'Eliminó', SELECT: 'Consultó', LOGIN: 'Ingresó', LOGIN_FAIL: 'Ingreso fallido', LOGOUT: 'Salió',
    'UPDATE-ANULAR': 'Anuló', 'UPDATE-APROBAR': 'Aprobó', 'UPDATE-ENTREGAR': 'Entregó', 'UPDATE-ERROR': 'Marcó con error', 'UPDATE-RECIBIR': 'Recibió' },
};

/* ------------------------------ FORMATOS ------------------------------
   Reglas del negocio además de las de la base (tipo, largo, CHECK).    */
const CEDULA = { formato: 'cedula' }, RUC = { formato: 'ruc_ced' }, CEL = { formato: 'celular' }, FIJO = { formato: 'fijo' },
  MAIL = { formato: 'correo' }, NOMBRE = { formato: 'nombre' }, URL = { formato: 'url' }, NACIMIENTO = { formato: 'nacimiento' };
DF.formatos = {
  emp_cedula: CEDULA, car_cedula: CEDULA, cli_ruc_ced: RUC, prv_ruc_ced: RUC,
  emp_celular: CEL, cli_celular: CEL, prv_celular: CEL,
  emp_telefono: FIJO, cli_telefono: FIJO, prv_telefono: FIJO, dep_telefono: FIJO,
  emp_mail: MAIL, cli_mail: MAIL, prv_mail: MAIL, dep_mail: MAIL, res_mail: MAIL,
  emp_nombre1: NOMBRE, emp_nombre2: NOMBRE, emp_apellido1: NOMBRE, emp_apellido2: NOMBRE,
  car_nombre1: NOMBRE, car_nombre2: NOMBRE, car_apellido1: NOMBRE, car_apellido2: NOMBRE, res_nombre_contacto: NOMBRE,
  pro_imagen_url: URL, emp_fotografia: URL,
  emp_fechanacimiento: { formato: 'nacimiento', min: 16, max: 80 }, car_fechanacimiento: { formato: 'nacimiento', min: 0, max: 110 },
  res_telefono: { formato: 'telefono_reserva' },
  usr_username: { formato: 'usuario' },
  rol_nombre: { formato: 'codigo' }, prm_modulo: { formato: 'codigo' }, prm_accion: { formato: 'codigo' }, par_clave: { formato: 'codigo' },
  id_ciudad: { formato: 'codigo' }, id_unidad_medida: { formato: 'codigo' }, id_tipo_cta: { formato: 'codigo' },
  id_cuenta: { formato: 'cuenta' },
};
void NACIMIENTO;

/* ------------------------------ REGLAS ENTRE CAMPOS ------------------------------
   Las mismas CHECK de varias columnas de la base, con mensajes claros.        */
const num = (v) => (v === null || v === undefined || v === '' ? null : Number(v));
DF.reglasTabla = {
  // Igual que fn_trg_parametros_validar: el IVA es una proporción (0.15 = 15 %).
  parametros: [{ campo: 'par_valor', prueba: (f) => f.par_clave !== 'IVA_TARIFA' || /^0(\.[0-9]{1,4})?$/.test(String(f.par_valor ?? '').trim()), mensaje: 'El IVA se escribe como proporción entre 0 y 1: 0.15 = 15 %, 0.12 = 12 %.' }],
  clientes: [
    { campo: 'cli_descuento', prueba: (f) => num(f.cli_descuento) === null || (num(f.cli_descuento) >= 0 && num(f.cli_descuento) <= 100), mensaje: 'El descuento va de 0 a 100 %.' },
    { campo: 'cli_montomaxcredito', prueba: (f) => num(f.cli_montomaxcredito) === null || num(f.cli_montomaxcredito) >= 0, mensaje: 'El crédito no puede ser negativo.' },
  ],
  pagos: [{ campo: 'pag_fecha_fin', prueba: (f) => !f.pag_fecha_inicio || !f.pag_fecha_fin || f.pag_fecha_fin >= f.pag_fecha_inicio, mensaje: 'La fecha final no puede ser anterior a la inicial.' }],
  cargosxempleado: [{ campo: 'cxe_fecha_fin', prueba: (f) => !f.cxe_fecha_fin || f.cxe_fecha_fin >= f.cxe_fecha_inicio, mensaje: '"Hasta" no puede ser anterior a "Desde".' }],
  insumos: [{ campo: 'ins_rendimiento_receta', prueba: (f) => (f.ins_es_subreceta ? num(f.ins_rendimiento_receta) > 0 : num(f.ins_rendimiento_receta) === null), mensaje: 'Las sub-recetas necesitan un rendimiento mayor a 0; los demás insumos lo dejan vacío.' }],
  productos_menu: [{ campo: 'pro_area_preparacion', prueba: (f) => (f.pro_requiere_preparacion ? f.pro_area_preparacion !== 'NIN' : f.pro_area_preparacion === 'NIN'), mensaje: 'Si requiere preparación elige Cocina o Barra; si no, elige Ninguna.' }],
  conversiones_um: [{ campo: 'id_um_destino', prueba: (f) => !f.id_um_origen || f.id_um_origen !== f.id_um_destino, mensaje: 'La unidad de destino debe ser distinta de la de origen.' }],
  recetas_subreceta: [{ campo: 'id_insumo', prueba: (f) => !f.id_subreceta || f.id_subreceta !== f.id_insumo, mensaje: 'Una sub-receta no puede ser ingrediente de sí misma.' }],
  grupos_modificadores: [{ campo: 'gmo_max_seleccion', prueba: (f) => num(f.gmo_max_seleccion) >= Math.max(1, num(f.gmo_min_seleccion) || 0), mensaje: 'El máximo debe ser al menos 1 y no menor que el mínimo.' }],
  ctaxasi: [{ campo: 'cxa_debe', prueba: (f) => (num(f.cxa_debe) > 0) !== (num(f.cxa_haber) > 0), mensaje: 'Cada línea va al Debe o al Haber, no a ambos.' }],
  insxaju: [{ campo: 'ixa_cantidad', prueba: (f) => num(f.ixa_cantidad) < 0 || f.ixa_tipo_motivo === 'CONTEO', mensaje: 'Solo las diferencias de conteo pueden ser positivas.' }],
};

/* ------------------------------ ACCIONES ------------------------------
   Botones de proceso por tabla: cuándo se muestran y qué datos piden.
   en: estados en que aplica · tono: estilo del botón · confirmar: texto
   campos: formulario (usa las mismas columnas del esquema)
   (fijo: se muestra sin editar · soloVer: además no se envía, es solo informativo)            */
/* requiere: [[condición sobre el documento, motivo]]. Si alguna no se cumple,
   el botón se muestra desactivado con el motivo a la vista (la base de datos
   también lo rechaza; esto evita presionar algo que va a fallar). */
const mayorQueCero = (v) => Number(v) > 0;
const porEnviar = (l) => String(l.estado_pxf).trim() === 'ABI';
// La caducidad se exige solo si el insumo de la línea es perecedero.
const esPerecedero = async (ctx) => Boolean(ctx.linea?.id_insumo)
  && (await DF.api.obtener('insumos', { id_insumo: ctx.linea.id_insumo })).fila?.ins_es_perecedero === true;
// Un insumo de la recepción está registrado si llegó algo o si se anotó por qué no llegó.
const registrada = (l) => Number(l.ixr_qty_recibida) > 0 || String(l.ixr_motivo ?? '').trim() !== '';
const faltan = (n) => `Falta registrar lo recibido de ${n} insumo${n === 1 ? '' : 's'} (los que siguen en 0 sin motivo). Si algo no llegó, regístralo con 0 y el motivo.`;

DF.accionesUI = {
  compra_crear: { tabla: 'compras', texto: 'Nueva orden de compra', icono: 'plus', crea: true, campos: [{ n: 'id_proveedor', de: 'compras' }, { n: 'oc_fechaentrega', de: 'compras', tipo: 'date', futuro: true }] },
  compra_agregar_insumo: { tabla: 'compras', texto: 'Agregar insumo', icono: 'plus', en: ['ABI'], linea: 'insxoc', campos: [{ n: 'id_insumo', de: 'insxoc', soloDe: (oc) => ({ t: 'insxprv', col: 'id_insumo', filtros: { id_proveedor: oc.id_proveedor } }), ayuda: 'Solo los insumos que ofrece el proveedor de esta orden.' }, { n: 'ixo_cantidad', de: 'insxoc' }, { n: 'id_um_compra', de: 'insxoc', opcional: true, ayuda: 'Solo las unidades en que se compra este insumo. Vacía = su unidad base.' }, { n: 'ixo_valor', de: 'insxoc' }] },
  compra_aprobar: { tabla: 'compras', texto: 'Aprobar', icono: 'check', tono: 'exito', en: ['ABI'], requiere: [[(f) => mayorQueCero(f.oc_total), 'Para aprobar, agrega al menos un insumo con su valor.']], confirmar: 'Se generará la recepción para bodega y el asiento contable. La orden ya no podrá modificarse.' },
  compra_anular: { tabla: 'compras', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI'], confirmar: 'La orden quedará anulada y no podrá usarse.' },
  recepcion_registrar_linea: { tabla: 'recepciones', texto: 'Registrar lo recibido', icono: 'package-check', en: ['PEN'], porLinea: 'insxrec', soloSiVarias: true, campos: [{ n: 'id_insumo', de: 'insxrec', fijo: true }, { n: 'id_um_compra', de: 'insxrec', fijo: true, soloVer: true }, { n: 'ixr_qty_recibida', de: 'insxrec' }, { n: 'ixr_lote_proveedor', de: 'insxrec' }, { n: 'ixr_fecha_caducidad', de: 'insxrec', futuro: true, obligatorioSi: { prueba: esPerecedero, cuando: (d) => Number(d.ixr_qty_recibida) > 0, ayuda: 'Obligatoria si llegó algo: este insumo es perecedero.', mensaje: 'Indica la caducidad: este insumo es perecedero.' } }, { n: 'ixr_motivo', de: 'insxrec' }] },
  recepcion_recibir: { tabla: 'recepciones', texto: 'Confirmar recepción', icono: 'package-check', tono: 'exito', en: ['PEN'], lineas: 'insxrec',
    // Con un solo insumo no hace falta registrarlo aparte: el botón abre su formulario y confirma al guardar.
    unaLinea: { accion: 'recepcion_registrar_linea', texto: 'Recibir y confirmar', nota: 'Al guardar, lo recibido ingresa a bodega como lote nuevo y la recepción queda confirmada.' },
    requiere: [[(f, l) => !l || l.length <= 1 || l.every(registrada), (f, l) => faltan(l.filter((x) => !registrada(x)).length)]],
    confirmar: 'Los insumos recibidos ingresarán a bodega como lotes nuevos.' },
  recepcion_cancelar: { tabla: 'recepciones', texto: 'Cancelar recepción', icono: 'ban', tono: 'peligro', en: ['PEN'], confirmar: 'La recepción quedará cancelada.' },
  inventario_inicial: { tabla: 'lotes_insumos', texto: 'Inventario inicial', icono: 'plus', crea: true, campos: [{ n: 'id_insumo', de: 'lotes_insumos' }, { n: 'lot_qty_inicial', de: 'lotes_insumos', ayuda: 'En la unidad base del insumo.' }, { n: 'lot_costo_unitario', de: 'lotes_insumos' }, { n: 'lot_fecha_caducidad', de: 'lotes_insumos', futuro: true }] },
  ajuste_agregar_lote: { tabla: 'ajustes', texto: 'Agregar lote', icono: 'plus', en: ['ABI'], linea: 'insxaju', campos: [{ n: 'id_lote', de: 'insxaju' }, { n: 'ixa_tipo_motivo', de: 'insxaju' }, { n: 'ixa_cantidad', de: 'insxaju' }, { n: 'ixa_observacion', de: 'insxaju' }] },
  ajuste_aprobar: { tabla: 'ajustes', texto: 'Aprobar', icono: 'check', tono: 'exito', en: ['ABI'], requiere: [[(f) => mayorQueCero(f.aju_num_produc), 'Para aprobar, agrega al menos un lote al ajuste.']], confirmar: 'Se actualizará el inventario de los lotes del ajuste.' },
  ajuste_anular: { tabla: 'ajustes', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI'], confirmar: 'El ajuste quedará anulado.' },
  produccion_crear: { tabla: 'producciones', texto: 'Nueva producción', icono: 'plus', crea: true, campos: [{ n: 'id_insumo', de: 'producciones', filtro: { ins_es_subreceta: true }, etiqueta: 'Sub-receta' }, { n: 'prd_cantidad', de: 'producciones' }, { n: 'id_empleado', de: 'producciones', etiqueta: 'Preparada por' }, { n: 'prd_fecha_caducidad', de: 'producciones', futuro: true }, { n: 'prd_observacion', de: 'producciones' }] },
  produccion_aprobar: { tabla: 'producciones', texto: 'Aprobar', icono: 'check', tono: 'exito', en: ['ABI'], confirmar: 'Se descontarán los ingredientes y se creará el lote de la sub-receta.' },
  produccion_anular: { tabla: 'producciones', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI'], confirmar: 'La producción quedará anulada.' },
  factura_crear: { tabla: 'facturas', texto: 'Nueva cuenta', icono: 'plus', crea: true, campos: [{ n: 'fac_descripcion', de: 'facturas', obligatorio: true, ayuda: 'Ej.: Mesa 4. El cliente y la forma de pago se eligen al cobrar.' }] },
  factura_agregar_producto: { tabla: 'facturas', texto: 'Agregar producto', icono: 'plus', en: ['ABI'], linea: 'proxfac', especial: 'producto' },
  factura_enviar: { tabla: 'facturas', texto: 'Enviar a cocina/barra', icono: 'chef-hat', tono: 'primario', en: ['ABI'], lineas: 'proxfac', requiere: [[(f, l) => !l || l.some(porEnviar), 'No hay productos nuevos para enviar.']], confirmar: 'Se crearán las comandas de lo que aún no se envió y se descontará el inventario.' },
  factura_descuento: { tabla: 'facturas', texto: 'Descuento', icono: 'percent', en: ['ABI'], requiere: [[(f) => mayorQueCero(f.fac_subtotal), 'Agrega productos antes de aplicar un descuento.']], campos: [{ n: 'es_porcentaje', tipo: 'opciones', etiqueta: 'Tipo', opciones: { true: 'Porcentaje', false: 'Valor en dólares' }, valor: 'true' }, { n: 'valor', tipo: 'numeric', etiqueta: 'Descuento', min: 0, escala: 2, obligatorio: true }] },
  factura_aprobar: { tabla: 'facturas', texto: 'Cobrar', icono: 'check', tono: 'exito', en: ['ABI'], lineas: 'proxfac', requiere: [[(f) => mayorQueCero(f.fac_subtotal), 'Para cobrar, agrega al menos un producto.'], [(f, l) => !l || !l.some(porEnviar), 'Hay productos sin enviar a cocina/barra: envíalos o quítalos antes de cobrar.'], [(f) => mayorQueCero(f.fac_total), 'El total es $0: reduce el descuento para poder cobrar.']], campos: [{ n: 'id_cliente', de: 'facturas', opcional: true, ayuda: 'Vacío = Consumidor final.' }, { n: 'fac_formapago', de: 'facturas' }], confirmar: 'Se emitirá la factura (aprobada) y se registrará el asiento contable.' },
  factura_anular: { tabla: 'facturas', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI'], lineas: 'proxfac', requiere: [[(f, l) => !l || !l.some((x) => String(x.estado_pxf).trim() === 'APR'), 'Ya se envió algo a cocina/barra: la cuenta se cobra. Si algo no se sirvió, cancela su comanda.']], confirmar: 'La cuenta quedará anulada.' },
  comanda_preparar: { tabla: 'comandas', texto: 'En preparación', icono: 'chef-hat', en: ['PEN'] },
  comanda_entregar: { tabla: 'comandas', texto: 'Entregar', icono: 'check', tono: 'exito', en: ['PEN', 'PRE'] },
  comanda_cancelar: { tabla: 'comandas', texto: 'Cancelar', icono: 'ban', tono: 'peligro', en: ['PEN', 'PRE'], confirmar: 'La comanda quedará cancelada.' },
  reserva_crear: { tabla: 'reservas', texto: 'Nueva reserva', icono: 'plus', crea: true, especial: 'reserva' },
  reserva_confirmar: { tabla: 'reservas', texto: 'Confirmar', icono: 'calendar-check', tono: 'exito', en: ['PEN'] },
  reserva_asistio: { tabla: 'reservas', texto: 'Asistió', icono: 'check', en: ['PEN', 'CNF'] },
  reserva_no_asistio: { tabla: 'reservas', texto: 'No asistió', icono: 'x', en: ['PEN', 'CNF'], confirmar: 'Se registrará que el cliente no llegó.' },
  reserva_cancelar: { tabla: 'reservas', texto: 'Cancelar', icono: 'ban', tono: 'peligro', en: ['PEN', 'CNF'], campos: [{ n: 'motivo', tipo: 'opciones', etiqueta: 'Motivo', obligatorio: true, opciones: { 'Cancelada por el cliente': 'Cancelada por el cliente', 'No se pudo confirmar': 'No se pudo confirmar', 'Restaurante sin disponibilidad': 'Sin disponibilidad', 'Reserva duplicada': 'Reserva duplicada' } }] },
  pago_generar_nomina: { tabla: 'pagos', texto: 'Generar nómina', icono: 'refresh-cw', en: ['ABI'], confirmar: 'Se incluirá a todos los empleados activos con su sueldo y el aporte al IESS.' },
  pago_agregar_bonificacion: { tabla: 'pagos', texto: 'Agregar bonificación', icono: 'plus', en: ['ABI'], linea: 'bonxempxpag', campos: [{ n: 'id_empleado', de: 'bonxempxpag' }, { n: 'id_bonificacion', de: 'bonxempxpag' }, { n: 'bxe_valor', de: 'bonxempxpag', opcional: true, ayuda: 'Vacío = valor sugerido de la bonificación.' }] },
  pago_agregar_descuento: { tabla: 'pagos', texto: 'Agregar descuento', icono: 'plus', en: ['ABI'], linea: 'desxempxpag', campos: [{ n: 'id_empleado', de: 'desxempxpag' }, { n: 'id_descuento', de: 'desxempxpag' }, { n: 'dxe_valor', de: 'desxempxpag', opcional: true, ayuda: 'Vacío = valor sugerido del descuento.' }] },
  pago_aprobar: { tabla: 'pagos', texto: 'Aprobar', icono: 'check', tono: 'exito', en: ['ABI'], confirmar: 'El rol de pagos quedará cerrado y se generará el asiento de nómina.' },
  pago_anular: { tabla: 'pagos', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI'], confirmar: 'El rol de pagos quedará anulado.' },
  asiento_agregar_linea: { tabla: 'asientos', texto: 'Agregar línea', icono: 'plus', en: ['ABI', 'PEN', 'ERR'], linea: 'ctaxasi', campos: [{ n: 'id_cuenta', de: 'ctaxasi', filtro: { cue_es_detalle: true } }, { n: 'id_centrocosto', de: 'ctaxasi' }, { n: 'cxa_debe', de: 'ctaxasi', opcional: true }, { n: 'cxa_haber', de: 'ctaxasi', opcional: true }] },
  asiento_aprobar: { tabla: 'asientos', texto: 'Aprobar', icono: 'check', tono: 'exito', en: ['ABI', 'PEN', 'ERR'], confirmar: 'Si el debe y el haber cuadran, el asiento se mayoriza. Si no, queda en estado Error.' },
  asiento_reabrir: { tabla: 'asientos', texto: 'Reabrir', icono: 'undo-2', en: ['ERR'] },
  asiento_anular: { tabla: 'asientos', texto: 'Anular', icono: 'ban', tono: 'peligro', en: ['ABI', 'PEN', 'ERR'], confirmar: 'El asiento quedará anulado.' },
  usuario_crear: { tabla: 'usuarios', texto: 'Nuevo usuario', icono: 'user-plus', crea: true, especial: 'usuario' },
  usuario_restablecer_clave: { tabla: 'usuarios', texto: 'Restablecer clave', icono: 'key-round', campos: [{ n: 'clave', tipo: 'clave', etiqueta: 'Clave temporal', obligatorio: true, ayuda: 'Mínimo 8 caracteres con letras y números. El usuario deberá cambiarla al ingresar.' }] },
  usuario_desbloquear: { tabla: 'usuarios', texto: 'Desbloquear', icono: 'lock-open', tono: 'exito', en: ['BLO'] },
  usuario_cerrar_sesiones: { tabla: 'usuarios', texto: 'Cerrar sesiones', icono: 'log-out', confirmar: 'El usuario deberá ingresar de nuevo en todos sus dispositivos.' },
};
