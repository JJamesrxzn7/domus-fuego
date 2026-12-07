/* =========================================================================
   MODELO · Permisos (tabla "permisos")
   Módulo: Seguridad · permisos SEGURIDAD
   Acciones que se pueden conceder por módulo.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'permisos',
  ruta: 'permisos',
  titulo: 'Permisos',
  modulo: 'SEGURIDAD',
  permisoVer: 'ADMINISTRAR',
  permisoEditar: 'ADMINISTRAR',
  pk: ['id_permiso'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_permiso', 'prm_modulo', 'prm_accion'],
  etiqueta: ['prm_modulo', 'prm_accion'], // columnas que forman el nombre legible del registro
  orden: [['prm_modulo', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_permiso: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    prm_modulo: { tipo: 'varchar', largo: 50, requerido: true },
    prm_accion: { tipo: 'varchar', largo: 50, requerido: true },
    prm_descripcion: { tipo: 'varchar', largo: 100 },
    estado_prm: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
