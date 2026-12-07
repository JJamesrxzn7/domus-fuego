/* =========================================================================
   MODELO · Roles por usuario (tabla "usuariosxroles")
   Módulo: Seguridad · permisos SEGURIDAD
   Qué roles tiene cada usuario.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'usuariosxroles',
  ruta: 'usuariosxroles',
  titulo: 'Roles por usuario',
  modulo: 'SEGURIDAD',
  permisoVer: 'ADMINISTRAR',
  permisoEditar: 'ADMINISTRAR',
  pk: ['id_usuario', 'id_rol'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_usuario', 'id_rol'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_usuario', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_usuario: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    id_rol: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'roles', columna: 'id_rol' } },
    estado_uxr: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
