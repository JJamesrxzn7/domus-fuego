/* =========================================================================
   MODELO · Recetas de sub-recetas (tabla "recetas_subreceta")
   Módulo: Inventario · permisos MENU
   Ingredientes para una tanda de cada sub-receta.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'recetas_subreceta',
  ruta: 'recetas-subreceta',
  titulo: 'Recetas de sub-recetas',
  modulo: 'MENU',
  permisoVer: 'VER',
  permisoEditar: 'EDITAR',
  pk: ['id_receta_sub'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_receta_sub'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['id_subreceta', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.id_subreceta && d.id_subreceta === d.id_insumo ? { campo: 'id_insumo', mensaje: 'Una sub-receta no puede ser ingrediente de sí misma.' } : null),
  ],
  columnas: {
    id_receta_sub: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_subreceta: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    id_insumo: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'insumos', columna: 'id_insumo' } },
    rsu_cantidad: { tipo: 'decimal', precision: 10, escala: 2, requerido: true, minExclusivo: 0 },
    rsu_porcentaje_merma: { tipo: 'decimal', precision: 5, escala: 2, requerido: true, defecto: true, min: 0, maxExclusivo: 100 },
    rsu_instrucciones: { tipo: 'varchar', largo: 150 },
  },
  acciones: {},
});
