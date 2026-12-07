/* =========================================================================
   MODELO · Detalle de comandas (tabla "proxcom")
   Módulo: Ventas · permisos COMANDAS
   Productos que debe preparar cocina o barra.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'proxcom',
  ruta: 'proxcom',
  titulo: 'Detalle de comandas',
  modulo: 'COMANDAS',
  permisoVer: 'VER',
  permisoEditar: 'DESPACHAR',
  pk: ['id_comanda', 'pxf_linea'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_comanda'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['pxf_linea', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_comanda: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'comandas', columna: 'id_comanda' } },
    id_factura: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'facturas', columna: 'id_factura' } },
    pxf_linea: { tipo: 'entero_corto', requerido: true, pk: true },
    id_producto: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'productos_menu', columna: 'id_producto' } },
    pxc_cantidad: { tipo: 'entero', requerido: true, minExclusivo: 0 },
    pxc_qty_entregada: { tipo: 'entero', requerido: true, defecto: true, min: 0 },
    pxc_motivo: { tipo: 'varchar', largo: 60 },
    estado_pxc: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['PEN', 'PRE', 'ENT', 'CAN'] },
  },
  acciones: {},
});
