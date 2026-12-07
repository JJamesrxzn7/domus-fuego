/* =========================================================================
   MODELO · Descuentos en nómina (tabla "desxempxpag")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Descuentos aplicados a cada empleado en un rol de pagos.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'desxempxpag',
  ruta: 'desxempxpag',
  titulo: 'Descuentos en nómina',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_pago', 'id_empleado', 'id_descuento', 'dxe_fecha'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['estado_dxe'],
  ocultas: [],
  busqueda: ['id_pago', 'id_empleado', 'id_descuento'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['dxe_fecha', 'desc']],
  columnaFecha: 'dxe_fecha',
  condicion: null,
  padre: { tabla: 'pagos', claves: { id_pago: 'id_pago' }, columna: 'estado_pag', valores: ['ABI'] },
  columnas: {
    id_pago: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'pagos', columna: 'id_pago' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    id_descuento: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'descuentos', columna: 'id_descuento' } },
    dxe_fecha: { tipo: 'fecha', requerido: true, defecto: true, pk: true },
    dxe_valor: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    estado_dxe: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
