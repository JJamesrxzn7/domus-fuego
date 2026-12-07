/* =========================================================================
   MODELO · Clientes (tabla "clientes")
   Módulo: Ventas · permisos VENTAS
   Datos de facturación de los clientes.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'clientes',
  ruta: 'clientes',
  titulo: 'Clientes',
  modulo: 'VENTAS',
  permisoVer: 'VER',
  permisoEditar: 'FACTURAR',
  pk: ['id_cliente'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_cliente', 'cli_nombre'],
  etiqueta: ['cli_nombre'], // columnas que forman el nombre legible del registro
  orden: [['cli_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_cliente: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    cli_nombre: { tipo: 'varchar', largo: 60, requerido: true },
    cli_ruc_ced: { tipo: 'varchar', largo: 13, requerido: true },
    cli_telefono: { tipo: 'varchar', largo: 10 },
    cli_mail: { tipo: 'varchar', largo: 60 },
    id_ciudad: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'ciudades', columna: 'id_ciudad' } },
    cli_celular: { tipo: 'varchar', largo: 10 },
    cli_direccion: { tipo: 'varchar', largo: 80 },
    cli_montomaxcredito: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    cli_descuento: { tipo: 'decimal', precision: 5, escala: 2, requerido: true, defecto: true, min: 0, max: 100 },
    estado_cli: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
