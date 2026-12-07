/* =========================================================================
   MODELO · Bonificaciones en nómina (tabla "bonxempxpag")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Bonificaciones aplicadas a cada empleado en un rol de pagos.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'bonxempxpag',
  ruta: 'bonxempxpag',
  titulo: 'Bonificaciones en nómina',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_pago', 'id_empleado', 'id_bonificacion', 'bxe_fecha'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['estado_bxe'],
  ocultas: [],
  busqueda: ['id_pago', 'id_empleado', 'id_bonificacion'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['bxe_fecha', 'desc']],
  columnaFecha: 'bxe_fecha',
  condicion: null,
  padre: { tabla: 'pagos', claves: { id_pago: 'id_pago' }, columna: 'estado_pag', valores: ['ABI'] },
  columnas: {
    id_pago: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'pagos', columna: 'id_pago' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    id_bonificacion: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'bonificaciones', columna: 'id_bonificacion' } },
    bxe_fecha: { tipo: 'fecha', requerido: true, defecto: true, pk: true },
    bxe_valor: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    estado_bxe: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
