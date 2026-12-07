/* =========================================================================
   MODELO · Facturas (tabla "facturas")
   Módulo: Ventas · permisos VENTAS
   Ventas del punto de venta. Al aprobarlas se envían las comandas y se descuenta el inventario.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'facturas',
  ruta: 'facturas',
  titulo: 'Facturas',
  modulo: 'VENTAS',
  permisoVer: 'VER',
  permisoEditar: 'FACTURAR',
  pk: ['id_factura'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['id_empleado', 'fac_fecha', 'fac_subtotal', 'fac_descuento', 'fac_iva', 'fac_total', 'fac_costo_total', 'estado_fac'],
  ocultas: [],
  busqueda: ['id_factura'],
  etiqueta: ['id_factura'], // columnas que forman el nombre legible del registro
  orden: [['fac_fecha', 'desc']],
  columnaFecha: 'fac_fecha',
  condicion: { columna: 'estado_fac', valores: ['ABI'] },
  padre: null,
  columnas: {
    id_factura: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_cliente: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'clientes', columna: 'id_cliente' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    fac_descripcion: { tipo: 'varchar', largo: 60 },
    fac_fecha: { tipo: 'fechahora', requerido: true, defecto: true },
    fac_subtotal: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    fac_descuento: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    fac_iva: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    fac_formapago: { tipo: 'varchar', largo: 20, requerido: true, defecto: true, valores: ['EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'CREDITO'] },
    fac_total: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    fac_costo_total: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_fac: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'FACTURAR', crea: true,
      descripcion: 'Abre una factura (sp_factura_crear). Sin cliente = consumidor final.',
      parametros: {
        id_cliente: { tipo: 'char', largo: 10 },
        fac_formapago: { tipo: 'varchar', largo: 20, valores: ['EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'CREDITO'], porDefecto: 'EFECTIVO' },
        fac_descripcion: { tipo: 'varchar', largo: 60 },
      },
      mensaje: 'Factura creada. Agrega los productos.',
    },
    agregarProducto: {
      metodo: 'post', ruta: '/:id_factura/productos', permiso: 'FACTURAR',
      descripcion: 'Agrega un producto con sus opciones (sp_factura_agregar_producto).',
      parametros: {
        id_producto: { tipo: 'char', largo: 10, requerido: true },
        pxf_cantidad: { tipo: 'entero', requerido: true, min: 1, max: 99 },
        modificadores: { tipo: 'lista', largoElemento: 10, maximo: 20 },
        pxf_observacion: { tipo: 'varchar', largo: 150 },
      },
      mensaje: 'Producto agregado.',
    },
    quitarProducto: {
      metodo: 'delete', ruta: '/:id_factura/productos/:pxf_linea', permiso: 'FACTURAR',
      descripcion: 'Quita una línea de la factura abierta (sp_factura_quitar_linea).',
      parametrosUrl: { pxf_linea: { tipo: 'entero_corto', requerido: true, min: 1 } },
      mensaje: 'Producto quitado de la factura.',
    },
    descuento: {
      metodo: 'post', ruta: '/:id_factura/descuento', permiso: 'FACTURAR',
      descripcion: 'Aplica un descuento en valor o porcentaje (sp_factura_descuento).',
      parametros: {
        valor: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, min: 0 },
        es_porcentaje: { tipo: 'bool', porDefecto: false },
      },
      mensaje: 'Descuento aplicado.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_factura/aprobar', permiso: 'APROBAR',
      descripcion: 'Cobra y aprueba: envía las comandas, descuenta inventario y crea el asiento.',
      mensaje: 'Factura aprobada: se enviaron las comandas y se descontó el inventario.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_factura/anular', permiso: 'ANULAR',
      descripcion: 'Anula la factura.',
      mensaje: 'Factura anulada.',
    },
  },
});
