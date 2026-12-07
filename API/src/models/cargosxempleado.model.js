/* =========================================================================
   MODELO · Cargos por empleado (tabla "cargosxempleado")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Historial de cargos de cada empleado.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'cargosxempleado',
  ruta: 'cargosxempleado',
  titulo: 'Cargos por empleado',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_cargo', 'id_empleado', 'cxe_fecha_inicio'],
  crear: true,
  editar: true,
  eliminar: 'logico',
  soloLectura: [],
  ocultas: [],
  busqueda: ['id_cargo', 'id_empleado'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['cxe_fecha_inicio', 'desc']],
  columnaFecha: 'cxe_fecha_inicio',
  condicion: null,
  padre: null,
  reglasTabla: [
    (d) => (d.cxe_fecha_fin && d.cxe_fecha_inicio && d.cxe_fecha_fin < d.cxe_fecha_inicio ? { campo: 'cxe_fecha_fin', mensaje: 'No puede ser anterior a la fecha de inicio.' } : null),
  ],
  columnas: {
    id_cargo: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'cargos', columna: 'id_cargo' } },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, pk: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    cxe_fecha_inicio: { tipo: 'fecha', requerido: true, pk: true },
    cxe_fecha_fin: { tipo: 'fecha' },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_cxe: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA'] },
  },
  acciones: {},
});
