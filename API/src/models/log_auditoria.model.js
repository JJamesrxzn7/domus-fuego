/* =========================================================================
   MODELO · Auditoría (tabla "log_auditoria")
   Módulo: Seguridad · permisos SEGURIDAD
   Bitácora de todo lo que se crea, modifica, aprueba o anula, y de los ingresos al sistema.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'log_auditoria',
  ruta: 'log-auditoria',
  titulo: 'Auditoría',
  modulo: 'SEGURIDAD',
  permisoVer: 'AUDITAR',
  permisoEditar: 'AUDITAR',
  pk: ['id_log'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_log'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['log_fechahora', 'desc']],
  columnaFecha: 'log_fechahora',
  condicion: null,
  padre: null,
  columnas: {
    id_log: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_usuario: { tipo: 'char', largo: 10, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    log_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    log_tablaafectada: { tipo: 'varchar', largo: 50, requerido: true },
    log_accion: { tipo: 'varchar', largo: 20, requerido: true, valores: ['INSERT', 'UPDATE', 'DELETE', 'SELECT', 'LOGIN', 'LOGIN_FAIL', 'LOGOUT', 'UPDATE-ANULAR', 'UPDATE-APROBAR', 'UPDATE-ENTREGAR', 'UPDATE-ERROR', 'UPDATE-RECIBIR'] },
    log_ip: { tipo: 'varchar', largo: 45 },
    log_valoranterior: { tipo: 'json' },
    log_valornuevo: { tipo: 'json' },
  },
  acciones: {},
});
