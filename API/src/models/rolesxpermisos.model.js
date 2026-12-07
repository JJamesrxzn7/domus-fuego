/* =========================================================================
   MODELO · Permisos por rol (tabla "rolesxpermisos")
   Módulo: Seguridad · permisos SEGURIDAD
   Qué permisos tiene cada rol.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'rolesxpermisos',
  ruta: 'rolesxpermisos',
  titulo: 'Permisos por rol',
  modulo: 'SEGURIDAD',
  permisoVer: 'ADMINISTRAR',
  permisoEditar: 'ADMINISTRAR',
  pk: ['id_rol', 'id_permiso'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_rol', 'id_permiso'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_rol', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_rol: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'roles', columna: 'id_rol' } },
    id_permiso: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'permisos', columna: 'id_permiso' } },
    estado_rxp: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
