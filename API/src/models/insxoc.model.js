/* =========================================================================
   MODELO · Detalle de compras (tabla "insxoc")
   Módulo: Compras · permisos COMPRAS
   Insumos de cada orden de compra.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'insxoc',
  ruta: 'insxoc',
  titulo: 'Detalle de compras',
  modulo: 'COMPRAS',
  permisoVer: 'VER',
  permisoEditar: 'CREAR',
  pk: ['id_compra', 'id_insumo'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['ixo_subtotal', 'estado_ixo'],
  ocultas: [],
  busqueda: ['id_compra', 'id_insumo'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_compra', 'desc']],
  columnaFecha: null,
  condicion: null,
  padre: { tabla: 'compras', claves: { id_compra: 'id_compra' }, columna: 'estado_oc', valores: ['ABI'] },
  columnas: {
    id_compra: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'compras', columna: 'id_compra' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_um_compra: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'unidades_medida', columna: 'id_unidad_medida' } },
    ixo_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    ixo_valor: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, min: 0 },
    ixo_subtotal: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    estado_ixo: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
