/* =========================================================================
   MODELO · Tipos de descuento (tabla "descuentos")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Catálogo de descuentos (IESS, anticipos…).
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'descuentos',
  ruta: 'descuentos',
  titulo: 'Tipos de descuento',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_descuento'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_descuento', 'des_descripcion'],
  etiqueta: ['des_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['des_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_descuento: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    des_descripcion: { tipo: 'varchar', largo: 40, requerido: true },
    des_valor: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    estado_des: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
