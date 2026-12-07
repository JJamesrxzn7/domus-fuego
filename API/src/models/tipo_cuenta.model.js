/* =========================================================================
   MODELO · Tipos de cuenta (tabla "tipo_cuenta")
   Módulo: Contabilidad · permisos CONTABILIDAD
   Activo, pasivo, patrimonio, ingresos, gastos…
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'tipo_cuenta',
  ruta: 'tipo-cuenta',
  titulo: 'Tipos de cuenta',
  modulo: 'CONTABILIDAD',
  permisoVer: 'VER',
  permisoEditar: 'REGISTRAR',
  pk: ['id_tipo_cta'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_tipo_cta', 'tip_descripcion'],
  etiqueta: ['tip_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['id_tipo_cta', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_tipo_cta: { tipo: 'char', largo: 3, requerido: true, pk: true },
    tip_descripcion: { tipo: 'varchar', largo: 20, requerido: true },
  },
  acciones: {},
});
