/* =========================================================================
   MODELO · Asientos contables (tabla "asientos")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Libro diario. Los automáticos vienen de compras, ventas, ajustes y nómina.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'asientos',
  ruta: 'asientos',
  titulo: 'Asientos contables',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_asiento'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['asi_total_debe', 'asi_total_haber', 'asi_fechahora', 'asi_origen', 'asi_documento', 'estado_asi'],
  ocultas: [],
  busqueda: ['id_asiento', 'asi_descripcion'],
  etiqueta: ['id_asiento', 'asi_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['asi_fechahora', 'desc']],
  columnaFecha: 'asi_fechahora',
  condicion: { columna: 'estado_asi', valores: ['ABI', 'PEN', 'ERR'] },
  padre: null,
  columnas: {
    id_asiento: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    asi_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
    asi_total_debe: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    asi_total_haber: { tipo: 'decimal', precision: 12, escala: 2, requerido: true, defecto: true },
    asi_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    asi_origen: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['MAN', 'COM', 'VEN', 'AJU', 'NOM'] },
    asi_documento: { tipo: 'char', largo: 10 },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_asi: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'PEN', 'ERR', 'ANU', 'APR'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'REGISTRAR', crea: true,
      descripcion: 'Crea un asiento manual abierto (sp_asiento_crear).',
      parametros: {
        asi_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
      },
      mensaje: 'Asiento creado. Agrega las líneas del Debe y el Haber.',
    },
    agregarLinea: {
      metodo: 'post', ruta: '/:id_asiento/lineas', permiso: 'REGISTRAR',
      descripcion: 'Agrega una línea al asiento (sp_asiento_agregar_linea).',
      parametros: {
        id_cuenta: { tipo: 'varchar', largo: 15, requerido: true },
        cxa_debe: { tipo: 'decimal', precision: 12, escala: 2, min: 0, porDefecto: 0 },
        cxa_haber: { tipo: 'decimal', precision: 12, escala: 2, min: 0, porDefecto: 0 },
        id_centrocosto: { tipo: 'char', largo: 10 },
      },
      mensaje: 'Línea agregada al asiento.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_asiento/aprobar', permiso: 'APROBAR',
      descripcion: 'Aprueba y mayoriza el asiento si cuadra; si no, queda en estado Error.',
      mensaje: (r) => (String(r).startsWith('APR') ? 'Asiento aprobado y mayorizado.' : `El asiento no cuadra: quedó en estado Error. ${String(r).split(': ')[1] || ''}`.trim()),
    },
    reabrir: {
      metodo: 'post', ruta: '/:id_asiento/reabrir', permiso: 'APROBAR',
      descripcion: 'Reabre un asiento pendiente o con error.',
      mensaje: 'Asiento reabierto.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_asiento/anular', permiso: 'APROBAR',
      descripcion: 'Anula el asiento.',
      mensaje: 'Asiento anulado.',
    },
  },
});
