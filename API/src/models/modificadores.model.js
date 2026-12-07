/* =========================================================================
   MODELO · Opciones (modificadores) (tabla "modificadores")
   Módulo: Menú y recetas · permisos MENU
   Cada opción de un grupo y su precio extra.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'modificadores',
  ruta: 'modificadores',
  titulo: 'Opciones (modificadores)',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_modificador'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_modificador', 'mod_nombre'],
  etiqueta: ['mod_nombre'], // columnas que forman el nombre legible del registro
  orden: [['mod_orden', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_modificador: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_grupo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'grupos_modificadores', columna: 'id_grupo' } },
    mod_nombre: { tipo: 'varchar', largo: 40, requerido: true },
    mod_precio_extra: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    mod_orden: { tipo: 'entero', requerido: true, defecto: true },
    estado_mod: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
