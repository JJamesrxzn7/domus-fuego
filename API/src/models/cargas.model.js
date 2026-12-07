/* =========================================================================
   MODELO · Cargas familiares (tabla "cargas")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Dependientes de cada empleado.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'cargas',
  ruta: 'cargas',
  titulo: 'Cargas familiares',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_carga'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_carga', 'car_nombre1', 'car_apellido1'],
  etiqueta: ['car_nombre1', 'car_apellido1'], // columnas que forman el nombre legible del registro
  orden: [['car_apellido1', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_carga: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    car_cedula: { tipo: 'varchar', largo: 20, requerido: true },
    car_apellido1: { tipo: 'varchar', largo: 30, requerido: true },
    car_apellido2: { tipo: 'varchar', largo: 30 },
    car_nombre1: { tipo: 'varchar', largo: 30, requerido: true },
    car_nombre2: { tipo: 'varchar', largo: 30 },
    car_sexo: { tipo: 'char', largo: 1, valores: ['M', 'F', 'H'] },
    car_fechanacimiento: { tipo: 'fecha', requerido: true },
    car_parentesco: { tipo: 'varchar', largo: 20 },
    car_estadocivil: { tipo: 'varchar', largo: 20 },
    car_dependencia: { tipo: 'varchar', largo: 20 },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_car: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
