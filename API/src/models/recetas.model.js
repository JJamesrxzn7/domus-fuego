/* =========================================================================
   MODELO · Recetas (tabla "recetas")
   Módulo: Menú y recetas · permisos MENU
   Insumos que consume una unidad de cada producto.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'recetas',
  ruta: 'recetas',
  titulo: 'Recetas',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_receta'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_receta'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_producto', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_receta: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_producto: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'productos_menu', columna: 'id_producto' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    rec_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    rec_porcentaje_merma: { tipo: 'decimal', precision: 5, escala: 2, requerido: true, defecto: true, min: 0, maxExclusivo: 100 },
    rec_instrucciones: { tipo: 'varchar', largo: 150 },
  },
  acciones: {},
});
