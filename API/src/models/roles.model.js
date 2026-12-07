/* =========================================================================
   MODELO · Roles (tabla "roles")
   Módulo: Seguridad · permisos SEGURIDAD
   Perfiles de acceso. ADMINISTRADOR tiene acceso total.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'roles',
  ruta: 'roles',
  titulo: 'Roles',
  modulo: 'SEGURIDAD',
  permisoVer: 'ADMINISTRAR',
  permisoEditar: 'ADMINISTRAR',
  pk: ['id_rol'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_rol', 'rol_nombre'],
  etiqueta: ['rol_nombre'], // columnas que forman el nombre legible del registro
  orden: [['rol_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_rol: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    rol_nombre: { tipo: 'varchar', largo: 50, requerido: true },
    rol_descripcion: { tipo: 'varchar', largo: 100 },
    estado_rol: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
