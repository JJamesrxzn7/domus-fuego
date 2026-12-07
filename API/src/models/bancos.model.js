/* =========================================================================
   MODELO · Bancos (tabla "bancos")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Instituciones financieras.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'bancos',
  ruta: 'bancos',
  titulo: 'Bancos',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_banco'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_banco', 'ban_nombre'],
  etiqueta: ['ban_nombre'], // columnas que forman el nombre legible del registro
  orden: [['ban_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_banco: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    ban_nombre: { tipo: 'varchar', largo: 50, requerido: true },
    estado_ban: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
