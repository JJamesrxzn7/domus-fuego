/* =========================================================================
   MODELO · Opciones por producto (tabla "productosxgrupos")
   Módulo: Menú y recetas · permisos MENU
   Qué grupos de opciones ofrece cada producto.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'productosxgrupos',
  ruta: 'productosxgrupos',
  titulo: 'Opciones por producto',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_producto', 'id_grupo'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_producto', 'id_grupo'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['pxg_orden', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_producto: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'productos_menu', columna: 'id_producto' } },
    id_grupo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'grupos_modificadores', columna: 'id_grupo' } },
    pxg_orden: { tipo: 'entero', requerido: true, defecto: true },
  },
  acciones: {},
});
