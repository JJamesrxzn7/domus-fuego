/* =========================================================================
   MODELO · Departamentos (tabla "departamentos")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Áreas del restaurante y su responsable.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'departamentos',
  ruta: 'departamentos',
  titulo: 'Departamentos',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_departamento'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_departamento', 'dep_nombre'],
  etiqueta: ['dep_nombre'], // columnas que forman el nombre legible del registro
  orden: [['dep_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_departamento: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_empleado: { tipo: 'char', largo: 10, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    dep_nombre: { tipo: 'varchar', largo: 30, requerido: true },
    dep_telefono: { tipo: 'varchar', largo: 10 },
    dep_mail: { tipo: 'varchar', largo: 60 },
    estado_dep: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
