/* =========================================================================
   MODELO · Empleados (tabla "empleados")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Personal del restaurante.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'empleados',
  ruta: 'empleados',
  titulo: 'Empleados',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_empleado'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_empleado', 'emp_nombre1', 'emp_apellido1'],
  etiqueta: ['emp_nombre1', 'emp_apellido1'], // columnas que forman el nombre legible del registro
  orden: [['emp_apellido1', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_empleado: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_departamento: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'departamentos', columna: 'id_departamento' } },
    emp_cedula: { tipo: 'varchar', largo: 20, requerido: true },
    emp_apellido1: { tipo: 'varchar', largo: 30, requerido: true },
    emp_apellido2: { tipo: 'varchar', largo: 30 },
    emp_nombre1: { tipo: 'varchar', largo: 30, requerido: true },
    emp_nombre2: { tipo: 'varchar', largo: 30 },
    emp_sexo: { tipo: 'char', largo: 1, valores: ['M', 'F', 'H'] },
    emp_fechanacimiento: { tipo: 'fecha', requerido: true },
    emp_sueldo: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, min: 0 },
    emp_direccion: { tipo: 'varchar', largo: 80 },
    emp_telefono: { tipo: 'varchar', largo: 10 },
    emp_celular: { tipo: 'varchar', largo: 10 },
    emp_fotografia: { tipo: 'varchar', largo: 255 },
    emp_mail: { tipo: 'varchar', largo: 60 },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_emp: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
