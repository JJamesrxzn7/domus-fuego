/* =========================================================================
   MODELO · Detalle de facturas (tabla "proxfac")
   Módulo: Ventas · permisos VENTAS
   Productos vendidos en cada factura.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'proxfac',
  ruta: 'proxfac',
  titulo: 'Detalle de facturas',
  modulo: 'VENTAS',
  permisoVer: 'VER',
  permisoEditar: 'FACTURAR',
  pk: ['id_factura', 'pxf_linea'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['pxf_subtotal', 'pxf_costo', 'estado_pxf'],
  ocultas: [],
  busqueda: ['id_factura'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['pxf_linea', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: { tabla: 'facturas', claves: { id_factura: 'id_factura' }, columna: 'estado_fac', valores: ['ABI'] },
  columnas: {
    id_factura: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'facturas', columna: 'id_factura' } },
    pxf_linea: { tipo: 'entero_corto', requerido: true, pk: true },
    id_producto: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'productos_menu', columna: 'id_producto' } },
    pxf_cantidad: { tipo: 'entero', requerido: true, minExclusivo: 0 },
    pxf_precio: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, min: 0 },
    pxf_subtotal: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    pxf_observacion: { tipo: 'varchar', largo: 150 },
    pxf_costo: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    estado_pxf: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
