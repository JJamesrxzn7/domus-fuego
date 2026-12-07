/* =========================================================================
   MODELO · Grupos de opciones (tabla "grupos_modificadores")
   Módulo: Menú y recetas · permisos MENU
   Ej.: "Papas a elección" o "Término de la carne", con cuántas opciones se eligen.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'grupos_modificadores',
  ruta: 'grupos-modificadores',
  titulo: 'Grupos de opciones',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_grupo'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_grupo', 'gmo_nombre'],
  etiqueta: ['gmo_nombre'], // columnas que forman el nombre legible del registro
  orden: [['gmo_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.gmo_min_seleccion !== undefined && d.gmo_max_seleccion !== undefined && d.gmo_max_seleccion < d.gmo_min_seleccion ? { campo: 'gmo_max_seleccion', mensaje: 'El máximo no puede ser menor que el mínimo.' } : null),
  ],
  columnas: {
    id_grupo: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    gmo_nombre: { tipo: 'varchar', largo: 40, requerido: true },
    gmo_min_seleccion: { tipo: 'entero', requerido: true, defecto: true, min: 0 },
    gmo_max_seleccion: { tipo: 'entero', requerido: true, defecto: true, min: 1 },
    estado_gmo: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
