/* =========================================================================
   MODELO · Insumos (tabla "insumos")
   Módulo: Inventario · permisos INVENTARIO
   Materia prima y sub-recetas. El stock y el costo se calculan con los lotes.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'insumos',
  ruta: 'insumos',
  titulo: 'Insumos',
  modulo: 'INVENTARIO',
  permisoVer: 'VER',
  permisoEditar: 'AJUSTAR',
  pk: ['id_insumo'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: ['ins_costo_promedio', 'ins_stock_actual'],
  ocultas: [],
  busqueda: ['id_insumo', 'ins_descripcion'],
  etiqueta: ['ins_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['ins_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.ins_es_subreceta === true && !(d.ins_rendimiento_receta > 0) ? { campo: 'ins_rendimiento_receta', mensaje: 'Una sub-receta necesita su rendimiento (mayor a 0).' } : d.ins_es_subreceta === false && d.ins_rendimiento_receta ? { campo: 'ins_rendimiento_receta', mensaje: 'Solo las sub-recetas llevan rendimiento.' } : null),
  ],
  columnas: {
    id_insumo: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_categoria: { tipo: 'char', largo: 10, fk: { tabla: 'categorias', columna: 'id_categoria' } },
    ins_descripcion: { tipo: 'varchar', largo: 60, requerido: true },
    id_um_base: { tipo: 'char', largo: 3, requerido: true, fk: { tabla: 'unidades_medida', columna: 'id_unidad_medida' } },
    ins_costo_promedio: { tipo: 'decimal', precision: 10, escala: 4, requerido: true, defecto: true, min: 0 },
    ins_stock_minimo: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    ins_stock_actual: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, defecto: true, min: 0 },
    ins_es_perecedero: { tipo: 'bool', requerido: true, defecto: true },
    ins_es_subreceta: { tipo: 'bool', requerido: true, defecto: true },
    ins_rendimiento_receta: { tipo: 'decimal', precision: 10, escala: 2 },
    ins_dias_vida_util: { tipo: 'entero' },
    estado_ins: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
