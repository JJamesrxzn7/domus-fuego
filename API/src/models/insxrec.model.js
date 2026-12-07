/* =========================================================================
   MODELO · Detalle de recepciones (tabla "insxrec")
   Módulo: Compras · permisos RECEPCIONES
   Cantidades recibidas por insumo.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'insxrec',
  ruta: 'insxrec',
  titulo: 'Detalle de recepciones',
  modulo: 'RECEPCIONES',
  permisoVer: 'VER',
  permisoEditar: 'RECIBIR',
  pk: ['id_recibo', 'id_insumo'],
  crear: false,
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_recibo', 'id_insumo'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_recibo', 'desc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_recibo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'recepciones', columna: 'id_recibo' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_um_compra: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'unidades_medida', columna: 'id_unidad_medida' } },
    ixr_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    ixr_qty_recibida: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    ixr_lote_proveedor: { tipo: 'varchar', largo: 30 },
    ixr_fecha_caducidad: { tipo: 'fecha' },
    ixr_motivo: { tipo: 'varchar', largo: 60 },
    estado_ixr: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['PEN', 'REC', 'CAN'] },
  },
  acciones: {},
});
