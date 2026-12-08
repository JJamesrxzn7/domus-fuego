/* =========================================================================
   MODELO · Lotes (tabla "lotes_insumos")
   Módulo: Inventario · permisos INVENTARIO
   Cada ingreso de inventario con su caducidad (salidas por FEFO: primero el que vence antes).
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'lotes_insumos',
  ruta: 'lotes-insumos',
  titulo: 'Lotes',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_lote'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: false,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_lote'],
  etiqueta: ['id_lote', 'lot_qty_disponible'], // columnas que forman el nombre legible del registro
  orden: [['lot_fecha_ingreso', 'desc']],
  columnaFecha: 'lot_fecha_ingreso',
  condicion: null,
  padre: null,
  filtrosEspeciales: {
    // ?vencidos=true: ya pasó su caducidad (hora de Ecuador) y sigue activo con saldo: falta darlo de baja.
    vencidos: () => ({
      estado_lot: 'ACT',
      lot_qty_disponible: { gt: 0 },
      lot_fecha_caducidad: { lt: new Date(`${new Date().toLocaleDateString('en-CA', { timeZone: 'America/Guayaquil' })}T00:00:00.000Z`) },
    }),
  },
  columnas: {
    id_lote: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    lot_origen: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['REC', 'PRD', 'INI', 'AJU'] },
    id_recibo: { tipo: 'char', largo: 10, fk: { tabla: 'recepciones', columna: 'id_recibo' } },
    id_produccion: { tipo: 'char', largo: 10, fk: { tabla: 'producciones', columna: 'id_produccion' } },
    lot_codigo_proveedor: { tipo: 'varchar', largo: 30 },
    lot_fecha_ingreso: { tipo: 'fecha', requerido: true, defecto: true },
    lot_fecha_caducidad: { tipo: 'fecha' },
    lot_qty_inicial: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    lot_qty_disponible: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, min: 0 },
    lot_costo_unitario: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, defecto: true, min: 0 },
    estado_lot: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'AGO', 'CAD'] },
  },
  acciones: {
    inventarioInicial: {
      metodo: 'post', ruta: '/', permiso: 'AJUSTAR', crea: true,
      descripcion: 'Registra un lote de inventario inicial (sp_inventario_inicial).',
      parametros: {
        id_insumo: { tipo: 'char', largo: 10, requerido: true },
        lot_qty_inicial: { tipo: 'decimal', precision: 10, escala: 2, minExclusivo: 0, requerido: true },
        lot_costo_unitario: { tipo: 'decimal', precision: 10, escala: 4, min: 0, requerido: true },
        lot_fecha_caducidad: { tipo: 'fecha' },
      },
      mensaje: 'Lote de inventario inicial registrado.',
    },
  },
});
