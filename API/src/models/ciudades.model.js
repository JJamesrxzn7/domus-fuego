/* =========================================================================
   MODELO · Ciudades (tabla "ciudades")
   Módulo: Configuración · permisos CATALOGOS
   Ciudades de clientes y proveedores.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'ciudades',
  ruta: 'ciudades',
  titulo: 'Ciudades',
  modulo: 'CATALOGOS',
  permisoVer: null, // catálogo: basta con haber iniciado sesión
  permisoEditar: 'EDITAR',
  pk: ['id_ciudad'],
  crear: true,
  editar: true,
  eliminar: 'fisico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_ciudad', 'ciu_descripcion'],
  etiqueta: ['ciu_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['ciu_descripcion', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_ciudad: { tipo: 'char', largo: 3, requerido: true, pk: true },
    ciu_descripcion: { tipo: 'varchar', largo: 30, requerido: true },
    ciu_provincia: { tipo: 'varchar', largo: 30 },
    ciu_region: { tipo: 'varchar', largo: 30 },
  },
  acciones: {},
});
