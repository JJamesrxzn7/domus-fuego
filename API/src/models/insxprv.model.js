/* =========================================================================
   MODELO · Insumos por proveedor (tabla "insxprv")
   Módulo: Compras · permisos COMPRAS
   Qué insumos ofrece cada proveedor: la orden de compra solo acepta estos.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'insxprv',
  ruta: 'insxprv',
  titulo: 'Insumos por proveedor',
  modulo: 'COMPRAS',
  permisoVer: 'VER',
  permisoEditar: 'CREAR',
  pk: ['id_proveedor', 'id_insumo'],
  crear: true,
  editar: false,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_proveedor', 'id_insumo'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_proveedor', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_proveedor: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'proveedores', columna: 'id_proveedor' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
  },
  acciones: {},
});
