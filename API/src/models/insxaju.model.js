/* =========================================================================
   MODELO · Detalle de ajustes (tabla "insxaju")
   Módulo: Inventario · permisos INVENTARIO
   Lotes afectados en cada ajuste.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'insxaju',
  ruta: 'insxaju',
  titulo: 'Detalle de ajustes',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_ajuste', 'id_lote'],
  crear: false,
  editar: false,
  eliminar: 'fisico',
  soloLectura: ['ixa_qty_ajustada', 'estado_ixa'],
  ocultas: [],
  busqueda: ['id_ajuste', 'id_lote'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_ajuste', 'desc']],
  columnaFecha: null,
  condicion: null,
  padre: { tabla: 'ajustes', claves: { id_ajuste: 'id_ajuste' }, columna: 'estado_aju', valores: ['ABI'] },
  columnas: {
    id_ajuste: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'ajustes', columna: 'id_ajuste' } },
    id_lote: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'lotes_insumos', columna: 'id_lote' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    ixa_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, distintoDe: 0 },
    ixa_qty_ajustada: { tipo: 'decimal', precision: 10, escala: 2 },
    ixa_tipo_motivo: { tipo: 'varchar', largo: 25, requerido: true, valores: ['CADUCIDAD', 'MERMA_COCINA', 'MERMA_PORCIONAMIENTO', 'DAÑO', 'ROBO', 'CONTEO'] },
    ixa_observacion: { tipo: 'varchar', largo: 150 },
    estado_ixa: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {},
});
