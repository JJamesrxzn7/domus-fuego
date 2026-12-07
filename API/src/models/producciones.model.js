/* =========================================================================
   MODELO · Producción interna (tabla "producciones")
   Módulo: Inventario · permisos INVENTARIO
   Preparación de sub-recetas (guacamole, sirope…). Al aprobar se descuentan ingredientes y se crea el lote.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'producciones',
  ruta: 'producciones',
  titulo: 'Producción interna',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'PRODUCIR',
  pk: ['id_produccion'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['id_insumo', 'prd_cantidad', 'prd_fechahora', 'prd_costo_total', 'estado_prd'],
  ocultas: [],
  busqueda: ['id_produccion'],
  etiqueta: ['id_produccion'], // columnas que forman el nombre legible del registro
  orden: [['prd_fechahora', 'desc']],
  columnaFecha: 'prd_fechahora',
  condicion: { columna: 'estado_prd', valores: ['ABI'] },
  padre: null,
  columnas: {
    id_produccion: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    prd_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    prd_fechahora: { tipo: 'fechahora', requerido: true, defecto: true },
    prd_fecha_caducidad: { tipo: 'fecha' },
    prd_costo_total: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    prd_observacion: { tipo: 'varchar', largo: 150 },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_prd: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'PRODUCIR', crea: true,
      descripcion: 'Registra una producción de sub-receta (sp_produccion_crear).',
      parametros: {
        id_insumo: { tipo: 'char', largo: 10, requerido: true },
        prd_cantidad: { tipo: 'decimal', precision: 10, escala: 2, minExclusivo: 0, requerido: true },
        id_empleado: { tipo: 'char', largo: 10 },
        prd_fecha_caducidad: { tipo: 'fecha' },
        prd_observacion: { tipo: 'varchar', largo: 150 },
      },
      mensaje: 'Producción registrada. Apruébala para mover el inventario.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_produccion/aprobar', permiso: 'PRODUCIR',
      descripcion: 'Aprueba: descuenta ingredientes y crea el lote producido.',
      mensaje: 'Producción aprobada: se descontaron los ingredientes y se creó el lote.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_produccion/anular', permiso: 'PRODUCIR',
      descripcion: 'Anula la producción.',
      mensaje: 'Producción anulada.',
    },
  },
});
