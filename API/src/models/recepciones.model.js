/* =========================================================================
   MODELO · Recepciones (tabla "recepciones")
   Módulo: Compras · permisos RECEPCIONES
   Bodega registra lo recibido, el lote del proveedor y la caducidad.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'recepciones',
  ruta: 'recepciones',
  titulo: 'Recepciones',
  modulo: 'RECEPCIONES',
  permisoVer: 'VER',
  permisoEditar: 'RECIBIR',
  pk: ['id_recibo'],
  crear: false,
  editar: true,
  eliminar: null,
  soloLectura: ['id_compra', 'rec_fechahora', 'rec_num_produc', 'estado_rec'],
  ocultas: [],
  busqueda: ['id_recibo'],
  etiqueta: ['id_recibo'], // columnas que forman el nombre legible del registro
  orden: [['rec_fechahora', 'desc']],
  columnaFecha: 'rec_fechahora',
  condicion: { columna: 'estado_rec', valores: ['PEN'] },
  padre: null,
  columnas: {
    id_recibo: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_compra: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'compras', columna: 'id_compra' } },
    rec_descripcion: { tipo: 'varchar', largo: 60 },
    rec_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    rec_num_produc: { tipo: 'entero', requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_rec: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['PEN', 'REC', 'CAN'] },
  },
  acciones: {
    registrarLinea: {
      metodo: 'post', ruta: '/:id_recibo/lineas', permiso: 'RECIBIR',
      descripcion: 'Registra lo recibido de un insumo (sp_recepcion_registrar_linea).',
      parametros: {
        id_insumo: { tipo: 'char', largo: 10, requerido: true },
        ixr_qty_recibida: { tipo: 'decimal', precision: 10, escala: 2, min: 0, requerido: true },
        ixr_lote_proveedor: { tipo: 'varchar', largo: 30 },
        ixr_fecha_caducidad: { tipo: 'fecha' },
        ixr_motivo: { tipo: 'varchar', largo: 60 },
      },
      mensaje: 'Cantidad recibida registrada.',
    },
    recibir: {
      metodo: 'post', ruta: '/:id_recibo/recibir', permiso: 'RECIBIR',
      descripcion: 'Confirma la recepción: los insumos entran a bodega como lotes.',
      mensaje: 'Recepción confirmada: los insumos ingresaron a bodega.',
    },
    cancelar: {
      metodo: 'post', ruta: '/:id_recibo/cancelar', permiso: 'RECIBIR',
      descripcion: 'Cancela la recepción.',
      mensaje: 'Recepción cancelada.',
    },
  },
});
