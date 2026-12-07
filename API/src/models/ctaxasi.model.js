/* =========================================================================
   MODELO · Detalle de asientos (tabla "ctaxasi")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Cuentas afectadas en cada asiento.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'ctaxasi',
  ruta: 'ctaxasi',
  titulo: 'Detalle de asientos',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_asiento', 'cxa_linea'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['estado_cxa'],
  ocultas: [],
  busqueda: ['id_asiento'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['cxa_linea', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: { tabla: 'asientos', claves: { id_asiento: 'id_asiento' }, columna: 'estado_asi', valores: ['ABI', 'PEN', 'ERR'] },
  columnas: {
    id_asiento: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'asientos', columna: 'id_asiento' } },
    cxa_linea: { tipo: 'entero_corto', requerido: true, pk: true },
    id_cuenta: { tipo: 'varchar', largo: 15, requerido: true, fk: { tabla: 'cuentas', columna: 'id_cuenta' } },
    id_centrocosto: { tipo: 'char', largo: 10, fk: { tabla: 'centros_costos', columna: 'id_centrocosto' } },
    cxa_debe: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true, min: 0 },
    cxa_haber: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true, min: 0 },
    estado_cxa: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'PEN', 'ERR', 'ANU', 'APR'] },
  },
  acciones: {},
});
