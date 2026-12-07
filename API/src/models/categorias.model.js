/* =========================================================================
   MODELO · Categorías (tabla "categorias")
   Módulo: Configuración · permisos CATALOGOS
   Categorías de la carta (menú) y de los insumos.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'categorias',
  ruta: 'categorias',
  titulo: 'Categorías',
  modulo: 'CATALOGOS',
  permisoVer: null, // catálogo: basta con haber iniciado sesión
  permisoEditar: 'EDITAR',
  pk: ['id_categoria'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_categoria', 'cat_nombre'],
  etiqueta: ['cat_nombre'], // columnas que forman el nombre legible del registro
  orden: [['cat_orden', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_categoria: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    cat_nombre: { tipo: 'varchar', largo: 50, requerido: true },
    cat_tipo: { tipo: 'char', largo: 3, requerido: true, valores: ['MEN', 'INS'] },
    cat_descripcion: { tipo: 'varchar', largo: 250 },
    cat_food_cost_objetivo: { tipo: 'decimal', precision: 5, escala: 4, minExclusivo: 0, maxExclusivo: 1 },
    cat_orden: { tipo: 'entero', requerido: true, defecto: true },
    estado_cat: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
