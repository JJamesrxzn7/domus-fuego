/* =========================================================================
   MODELO · Comandas (tabla "comandas")
   Módulo: Ventas · permisos COMANDAS
   Órdenes de preparación para cocina y barra.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'comandas',
  ruta: 'comandas',
  titulo: 'Comandas',
  modulo: 'COMANDAS',
  permisoVer: 'VER',
  permisoEditar: 'DESPACHAR',
  pk: ['id_comanda'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_comanda'],
  etiqueta: ['id_comanda'], // columnas que forman el nombre legible del registro
  orden: [['com_fechahora', 'desc']],
  columnaFecha: 'com_fechahora',
  condicion: null,
  padre: null,
  columnas: {
    id_comanda: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_factura: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'facturas', columna: 'id_factura' } },
    com_area: { tipo: 'char', largo: 3, requerido: true, valores: ['COC', 'BAR'] },
    com_descripcion: { tipo: 'varchar', largo: 60 },
    com_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    com_fecha_despacho: { tipo: 'fechahora' },
    com_num_produc: { tipo: 'entero', requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_com: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['PEN', 'PRE', 'ENT', 'CAN'] },
  },
  acciones: {
    preparar: {
      metodo: 'post', ruta: '/:id_comanda/preparar', permiso: 'DESPACHAR',
      descripcion: 'Marca la comanda en preparación.',
      mensaje: 'Comanda en preparación.',
    },
    entregar: {
      metodo: 'post', ruta: '/:id_comanda/entregar', permiso: 'DESPACHAR',
      descripcion: 'Marca la comanda como entregada.',
      mensaje: 'Comanda entregada.',
    },
    cancelar: {
      metodo: 'post', ruta: '/:id_comanda/cancelar', permiso: 'DESPACHAR',
      descripcion: 'Cancela la comanda.',
      mensaje: 'Comanda cancelada.',
    },
  },
});
