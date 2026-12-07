/* =========================================================================
   MODELO · Unidades de medida (tabla "unidades_medida")
   Módulo: Configuración · permisos CATALOGOS
   Gramos, mililitros, unidades, botellas…
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'unidades_medida',
  ruta: 'unidades-medida',
  titulo: 'Unidades de medida',
  modulo: 'CATALOGOS',
  permisoVer: null, // catálogo: basta con haber iniciado sesión
  permisoEditar: 'EDITAR',
  pk: ['id_unidad_medida'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_unidad_medida', 'um_descripcion'],
  etiqueta: ['um_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['um_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_unidad_medida: { tipo: 'char', largo: 3, requerido: true, pk: true },
    um_descripcion: { tipo: 'varchar', largo: 20, requerido: true },
    um_tipo: { tipo: 'varchar', largo: 10, requerido: true, defecto: true, valores: ['MASA', 'VOLUMEN', 'UNIDAD', 'EMPAQUE'] },
  },
  acciones: {},
});
