/* =========================================================================
   MODELO · Insumos por opción (tabla "modificadoresxinsumos")
   Módulo: Menú y recetas · permisos MENU
   Insumos extra que consume una opción (ej. "Fritas" usa aceite).
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'modificadoresxinsumos',
  ruta: 'modificadoresxinsumos',
  titulo: 'Insumos por opción',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_modificador', 'id_insumo'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_modificador', 'id_insumo'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_modificador', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_modificador: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'modificadores', columna: 'id_modificador' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    mxi_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    mxi_porcentaje_merma: { tipo: 'decimal', precision: 5, escala: 2, requerido: true, defecto: true, min: 0, maxExclusivo: 100 },
  },
  acciones: {},
});
