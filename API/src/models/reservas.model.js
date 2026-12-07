/* =========================================================================
   MODELO · Reservas (tabla "reservas")
   Módulo: Ventas · permisos RESERVAS
   Agenda de reservas recibidas por la web, teléfono o en el local.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'reservas',
  ruta: 'reservas',
  titulo: 'Reservas',
  modulo: 'RESERVAS',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_reserva'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['id_cliente', 'res_telefono', 'res_origen', 'res_fecha_registro', 'id_empleado', 'res_motivo_cancelacion', 'estado_res'],
  ocultas: [],
  busqueda: ['id_reserva'],
  etiqueta: [], // columnas que forman el nombre legible del registro
  orden: [['res_fecha', 'desc']],
  columnaFecha: 'res_fecha',
  condicion: { columna: 'estado_res', valores: ['PEN', 'CNF'] },
  padre: null,
  columnas: {
    id_reserva: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_cliente: { tipo: 'char', largo: 10, fk: { tabla: 'clientes', columna: 'id_cliente' } },
    res_nombre_contacto: { tipo: 'varchar', largo: 60, requerido: true },
    res_telefono: { tipo: 'varchar', largo: 15, requerido: true },
    res_mail: { tipo: 'varchar', largo: 60 },
    res_fecha: { tipo: 'fecha', requerido: true },
    res_hora: { tipo: 'hora', requerido: true },
    res_num_personas: { tipo: 'entero_corto', requerido: true, min: 1, max: 50 },
    res_ocasion: { tipo: 'varchar', largo: 40 },
    res_observaciones: { tipo: 'varchar', largo: 250 },
    res_origen: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['WEB', 'TEL', 'LOC'] },
    res_fecha_registro: { tipo: 'fechahora', requerido: true, defecto: true },
    id_empleado: { tipo: 'char', largo: 10, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    res_motivo_cancelacion: { tipo: 'varchar', largo: 150 },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_res: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['PEN', 'CNF', 'CAN', 'ASI', 'NAS'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'GESTIONAR', crea: true,
      descripcion: 'Registra una reserva recibida por teléfono o en el local (sp_reserva_crear, valida teléfono y fecha).',
      parametros: {
        res_nombre_contacto: { tipo: 'varchar', largo: 60, requerido: true },
        res_telefono: { tipo: 'varchar', largo: 15, requerido: true },
        res_fecha: { tipo: 'fecha', requerido: true },
        res_hora: { tipo: 'hora', requerido: true },
        res_num_personas: { tipo: 'entero_corto', min: 1, max: 50, requerido: true },
        res_mail: { tipo: 'varchar', largo: 60 },
        res_ocasion: { tipo: 'varchar', largo: 40 },
        res_observaciones: { tipo: 'varchar', largo: 250 },
        res_origen: { tipo: 'char', largo: 3, valores: ['TEL', 'LOC'], porDefecto: 'TEL' },
        id_cliente: { tipo: 'char', largo: 10 },
      },
      mensaje: 'Reserva registrada.',
    },
    confirmar: {
      metodo: 'post', ruta: '/:id_reserva/confirmar', permiso: 'GESTIONAR',
      descripcion: 'Confirma la reserva (queda a nombre del empleado del usuario).',
      mensaje: 'Reserva confirmada.',
    },
    cancelar: {
      metodo: 'post', ruta: '/:id_reserva/cancelar', permiso: 'GESTIONAR',
      descripcion: 'Cancela la reserva con un motivo.',
      parametros: {
        motivo: { tipo: 'varchar', largo: 150, requerido: true, patron: '^[\\s\\S]{3,}$', mensajePatron: 'Escribe el motivo (mínimo 3 caracteres).' },
      },
      mensaje: 'Reserva cancelada.',
    },
    asistio: {
      metodo: 'post', ruta: '/:id_reserva/asistio', permiso: 'GESTIONAR',
      descripcion: 'Registra que el cliente asistió.',
      mensaje: 'Asistencia registrada.',
    },
    noAsistio: {
      metodo: 'post', ruta: '/:id_reserva/no-asistio', permiso: 'GESTIONAR',
      descripcion: 'Registra que el cliente no asistió.',
      mensaje: 'Se registró que el cliente no asistió.',
    },
  },
});
