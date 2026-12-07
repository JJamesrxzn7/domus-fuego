/* =========================================================================
   MODELO · Plan de cuentas (tabla "cuentas")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Cuentas contables. Solo las de detalle reciben asientos.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'cuentas',
  ruta: 'cuentas',
  titulo: 'Plan de cuentas',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_cuenta'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: ['cue_debe00', 'cue_debe01', 'cue_debe02', 'cue_debe03', 'cue_debe04', 'cue_debe05', 'cue_debe06', 'cue_debe07', 'cue_debe08', 'cue_debe09', 'cue_debe10', 'cue_debe11', 'cue_debe12', 'cue_debe13', 'cue_haber00', 'cue_haber01', 'cue_haber02', 'cue_haber03', 'cue_haber04', 'cue_haber05', 'cue_haber06', 'cue_haber07', 'cue_haber08', 'cue_haber09', 'cue_haber10', 'cue_haber11', 'cue_haber12', 'cue_haber13'],
  ocultas: [],
  busqueda: ['id_cuenta', 'cue_descripcion'],
  etiqueta: ['id_cuenta', 'cue_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['id_cuenta', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_cuenta: { tipo: 'varchar', largo: 15, requerido: true, pk: true },
    cue_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
    cue_tipo: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'tipo_cuenta', columna: 'id_tipo_cta' } },
    cue_es_detalle: { tipo: 'bool', requerido: true, defecto: true },
    cue_debe00: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe01: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe02: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe03: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe04: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe05: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe06: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe07: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe08: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe09: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe10: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe11: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe12: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_debe13: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber00: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber01: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber02: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber03: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber04: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber05: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber06: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber07: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber08: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber09: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber10: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber11: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber12: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    cue_haber13: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_cue: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
