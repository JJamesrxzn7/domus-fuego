/* =========================================================================
   MODELO · Nómina por empleado (tabla "pagxemp")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Sueldo, bonificaciones, descuentos y neto de cada empleado.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'pagxemp',
  ruta: 'pagxemp',
  titulo: 'Nómina por empleado',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_pago', 'id_empleado'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: ['pxe_sueldo', 'pxe_bonificaciones', 'pxe_descuentos', 'pxe_valor_neto', 'estado_pxe'],
  ocultas: [],
  busqueda: ['id_pago', 'id_empleado'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_pago', 'desc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_pago: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'pagos', columna: 'id_pago' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    pxe_sueldo: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    pxe_bonificaciones: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    pxe_descuentos: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    pxe_valor_neto: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    estado_pxe: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
