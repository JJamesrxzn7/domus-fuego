/* =========================================================================
   MODELO · Centros de costo (tabla "centros_costos")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Agrupan gastos por área y su presupuesto mensual.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'centros_costos',
  ruta: 'centros-costos',
  titulo: 'Centros de costo',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_centrocosto'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_centrocosto', 'cco_nombre'],
  etiqueta: ['cco_nombre'], // columnas que forman el nombre legible del registro
  orden: [['cco_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_centrocosto: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_departamento: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'departamentos', columna: 'id_departamento' } },
    cco_nombre: { tipo: 'varchar', largo: 50, requerido: true },
    cco_presupuestomensual: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true, min: 0 },
    estado_cco: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
