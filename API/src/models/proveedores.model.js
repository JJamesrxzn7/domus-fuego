/* =========================================================================
   MODELO · Proveedores (tabla "proveedores")
   Módulo: Compras · permisos COMPRAS
   Empresas a las que se compra.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'proveedores',
  ruta: 'proveedores',
  titulo: 'Proveedores',
  modulo: 'COMPRAS',
  permisoVer: 'VER',
  permisoEditar: 'CREAR',
  pk: ['id_proveedor'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_proveedor', 'prv_nombre'],
  etiqueta: ['prv_nombre'], // columnas que forman el nombre legible del registro
  orden: [['prv_nombre', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_proveedor: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    prv_nombre: { tipo: 'varchar', largo: 60, requerido: true },
    prv_ruc_ced: { tipo: 'varchar', largo: 13, requerido: true },
    prv_telefono: { tipo: 'varchar', largo: 10 },
    prv_mail: { tipo: 'varchar', largo: 60 },
    id_ciudad: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'ciudades', columna: 'id_ciudad' } },
    prv_celular: { tipo: 'varchar', largo: 10 },
    prv_direccion: { tipo: 'varchar', largo: 80 },
    estado_prv: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
