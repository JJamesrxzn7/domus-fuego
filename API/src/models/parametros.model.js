/* =========================================================================
   MODELO · Parámetros del sistema (tabla "parametros")
   Módulo: Configuración · permisos CATALOGOS
   IVA, cuentas de los asientos automáticos, reglas de reservas…
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'parametros',
  ruta: 'parametros',
  titulo: 'Parámetros del sistema',
  modulo: 'CATALOGOS',
  permisoVer: null, // catálogo: basta con haber iniciado sesión
  permisoEditar: 'EDITAR',
  pk: ['par_clave'],
  crear: false,
  editar: true,
  eliminar: null,
  soloLectura: [],
  ocultas: [],
  busqueda: ['par_clave'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['par_clave', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    par_clave: { tipo: 'varchar', largo: 40, requerido: true, pk: true },
    par_valor: { tipo: 'varchar', largo: 60, requerido: true },
    par_descripcion: { tipo: 'varchar', largo: 150 },
  },
  acciones: {},
});
