/* =========================================================================
   MODELO · Modificadores vendidos (tabla "proxfacxmod")
   Módulo: Ventas · permisos VENTAS
   Opciones elegidas en cada línea de factura (papas, salsa, término…).
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'proxfacxmod',
  ruta: 'proxfacxmod',
  titulo: 'Modificadores vendidos',
  modulo: 'VENTAS',
  permisoVer: 'VER',
  permisoEditar: 'FACTURAR',
  pk: ['id_factura', 'pxf_linea', 'id_modificador'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_factura', 'id_modificador'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['pxf_linea', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_factura: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'facturas', columna: 'id_factura' } },
    pxf_linea: { tipo: 'entero_corto', requerido: true, pk: true },
    id_modificador: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'modificadores', columna: 'id_modificador' } },
    pfm_precio_extra: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
  },
  acciones: {},
});
