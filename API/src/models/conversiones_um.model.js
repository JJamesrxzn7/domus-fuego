/* =========================================================================
   MODELO · Conversiones de unidad (tabla "conversiones_um")
   Módulo: Inventario · permisos INVENTARIO
   Ej.: 1 botella de tequila = 750 ml; 1 kg de picaña = 1000 g.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'conversiones_um',
  ruta: 'conversiones-um',
  titulo: 'Conversiones de unidad',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_conversion'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_conversion'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_insumo', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.id_um_origen && d.id_um_origen === d.id_um_destino ? { campo: 'id_um_destino', mensaje: 'La unidad destino debe ser distinta de la de origen.' } : null),
  ],
  columnas: {
    id_conversion: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_um_origen: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'unidades_medida', columna: 'id_unidad_medida' } },
    id_um_destino: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'unidades_medida', columna: 'id_unidad_medida' } },
    factor_conversion: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, minExclusivo: 0 },
  },
  acciones: {},
});
