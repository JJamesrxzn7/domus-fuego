/* =========================================================================
   MODELO · Cargos (tabla "cargos")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Puestos de trabajo.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'cargos',
  ruta: 'cargos',
  titulo: 'Cargos',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_cargo'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_cargo', 'cgo_descripcion'],
  etiqueta: ['cgo_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['cgo_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_cargo: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    cgo_descripcion: { tipo: 'varchar', largo: 40, requerido: true },
    estado_cgo: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
