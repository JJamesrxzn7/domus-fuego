/* =========================================================================
   MODELO · Platos y bebidas (tabla "productos_menu")
   Módulo: Menú y recetas · permisos MENU
   Lo que se vende en la carta: precio, área de preparación y visibilidad en la web.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'productos_menu',
  ruta: 'productos-menu',
  titulo: 'Platos y bebidas',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_producto'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: ['pro_costo_receta'],
  ocultas: [],
  busqueda: ['id_producto', 'pro_descripcion'],
  etiqueta: ['pro_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['pro_orden', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.pro_requiere_preparacion === true && d.pro_area_preparacion === 'NIN' ? { campo: 'pro_area_preparacion', mensaje: 'Elige cocina o barra para un producto que se prepara.' } : d.pro_requiere_preparacion === false && d.pro_area_preparacion && d.pro_area_preparacion !== 'NIN' ? { campo: 'pro_area_preparacion', mensaje: 'Un producto sin preparación lleva área "NIN".' } : null),
  ],
  columnas: {
    id_producto: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_categoria: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'categorias', columna: 'id_categoria' } },
    pro_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
    pro_detalle: { tipo: 'varchar', largo: 250 },
    pro_porcion: { tipo: 'varchar', largo: 20 },
    pro_costo_receta: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, defecto: true },
    pro_precio_venta: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, min: 0 },
    pro_requiere_preparacion: { tipo: 'bool', requerido: true, defecto: true },
    pro_area_preparacion: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['COC', 'BAR', 'NIN'] },
    pro_imagen_url: { tipo: 'varchar', largo: 255 },
    pro_visible_web: { tipo: 'bool', requerido: true, defecto: true },
    pro_orden: { tipo: 'entero', requerido: true, defecto: true },
    estado_prod: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
