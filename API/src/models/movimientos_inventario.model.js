/* =========================================================================
   MODELO · Kárdex (tabla "movimientos_inventario")
   Módulo: Inventario · permisos INVENTARIO
   Historial de entradas y salidas por lote. Solo lectura.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'movimientos_inventario',
  ruta: 'movimientos-inventario',
  titulo: 'Kárdex',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_movimiento'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_movimiento'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['mov_fechahora', 'desc']],
  columnaFecha: 'mov_fechahora',
  condicion: null,
  padre: null,
  columnas: {
    id_movimiento: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    mov_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_lote: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'lotes_insumos', columna: 'id_lote' } },
    mov_tipo: { tipo: 'char', largo: 3, requerido: true, valores: ['INI', 'REC', 'VEN', 'AJU', 'PRC', 'PRP'] },
    mov_documento: { tipo: 'char', largo: 10 },
    mov_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, distintoDe: 0 },
    mov_costo_unitario: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
  },
  acciones: {},
});
