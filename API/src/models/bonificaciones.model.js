/* =========================================================================
   MODELO · Tipos de bonificación (tabla "bonificaciones")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Catálogo de bonificaciones y su valor sugerido.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'bonificaciones',
  ruta: 'bonificaciones',
  titulo: 'Tipos de bonificación',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_bonificacion'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_bonificacion', 'bon_descripcion'],
  etiqueta: ['bon_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['bon_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_bonificacion: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    bon_descripcion: { tipo: 'varchar', largo: 40, requerido: true },
    bon_valor: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    estado_bon: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
