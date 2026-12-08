/* =========================================================================
   MODELO · Órdenes de compra (tabla "compras")
   Módulo: Compras · permisos COMPRAS
   Pedidos a proveedores. Al aprobar se crea la recepción para bodega y el asiento contable.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'compras',
  ruta: 'compras',
  titulo: 'Órdenes de compra',
  modulo: 'COMPRAS',
  permisoVer: 'VER',
  permisoEditar: 'CREAR',
  pk: ['id_compra'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['oc_fecha', 'oc_subtotal', 'oc_iva', 'oc_total', 'estado_oc'],
  ocultas: [],
  busqueda: ['id_compra'],
  etiqueta: ['id_compra'], // columnas que forman el nombre legible del registro
  orden: [['oc_fecha', 'desc']],
  columnaFecha: 'oc_fecha',
  condicion: { columna: 'estado_oc', valores: ['ABI'] },
  padre: null,
  columnas: {
    id_compra: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_proveedor: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'proveedores', columna: 'id_proveedor' } },
    oc_fecha: { tipo: 'fechahora', requerido: true, defecto: true },
    oc_fechaentrega: { tipo: 'fecha' },
    oc_subtotal: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    oc_iva: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    oc_total: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_oc: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'CREAR', crea: true,
      descripcion: 'Crea una orden de compra abierta (sp_compra_crear).',
      parametros: {
        id_proveedor: { tipo: 'char', largo: 10, requerido: true },
        oc_fechaentrega: { tipo: 'fecha' }, // solo el día (AAAA-MM-DD); la columna es date (parche 18)
      },
      mensaje: 'Orden de compra creada. Agrega los insumos.',
    },
    agregarInsumo: {
      metodo: 'post', ruta: '/:id_compra/insumos', permiso: 'CREAR',
      descripcion: 'Agrega un insumo a la orden (sp_compra_agregar_insumo).',
      parametros: {
        id_insumo: { tipo: 'char', largo: 10, requerido: true },
        ixo_cantidad: { tipo: 'decimal', precision: 10, escala: 2, minExclusivo: 0, requerido: true },
        ixo_valor: { tipo: 'decimal', precision: 10, escala: 4, min: 0, requerido: true },
        id_um_compra: { tipo: 'char', largo: 3 },
      },
      mensaje: 'Insumo agregado a la orden.',
    },
    quitarInsumo: {
      metodo: 'delete', ruta: '/:id_compra/insumos/:id_insumo', permiso: 'CREAR',
      descripcion: 'Quita un insumo de la orden abierta (sp_compra_quitar_insumo).',
      parametrosUrl: { id_insumo: { tipo: 'char', largo: 10, requerido: true } },
      mensaje: 'Insumo quitado de la orden.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_compra/aprobar', permiso: 'APROBAR',
      descripcion: 'Aprueba: genera la recepción para bodega y el asiento contable.',
      mensaje: 'Orden aprobada. Se generó la recepción para bodega y el asiento contable.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_compra/anular', permiso: 'ANULAR',
      descripcion: 'Anula la orden de compra.',
      mensaje: 'Orden de compra anulada.',
    },
  },
});
