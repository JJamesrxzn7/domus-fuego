/* =========================================================================
   MODELO · Roles de pago (tabla "pagos")
   Módulo: Talento humano · permisos TALENTO_HUMANO
   Nómina por periodo. Genera, revisa y aprueba.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'pagos',
  ruta: 'pagos',
  titulo: 'Roles de pago',
  modulo: 'TALENTO_HUMANO',
  permisoVer: 'VER',
  permisoEditar: 'GESTIONAR',
  pk: ['id_pago'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: null,
  soloLectura: ['estado_pag'],
  ocultas: [],
  busqueda: ['id_pago', 'pag_descripcion'],
  etiqueta: ['pag_descripcion'], // columnas que forman el nombre legible del registro
  orden: [['pag_fecha_inicio', 'desc']],
  columnaFecha: 'pag_fecha_inicio',
  condicion: { columna: 'estado_pag', valores: ['ABI'] },
  padre: null,
  reglasTabla: [
    (d) => (d.pag_fecha_inicio && d.pag_fecha_fin && d.pag_fecha_fin < d.pag_fecha_inicio ? { campo: 'pag_fecha_fin', mensaje: 'No puede ser anterior a la fecha de inicio.' } : null),
  ],
  columnas: {
    id_pago: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    pag_descripcion: { tipo: 'varchar', largo: 40, requerido: true },
    pag_fecha_inicio: { tipo: 'fecha', requerido: true },
    pag_fecha_fin: { tipo: 'fecha', requerido: true },
    user_id: { tipo: 'char', largo: 10, defecto: true, generado: true, fk: { tabla: 'usuarios', columna: 'id_usuario' } },
    estado_pag: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ABI', 'APR', 'ANU'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'GESTIONAR', crea: true,
      descripcion: 'Crea un rol de pagos para un período (sp_pago_crear).',
      parametros: {
        pag_descripcion: { tipo: 'varchar', largo: 40, requerido: true },
        pag_fecha_inicio: { tipo: 'fecha', requerido: true },
        pag_fecha_fin: { tipo: 'fecha', requerido: true },
      },
      mensaje: 'Rol de pagos creado. Genera la nómina.',
    },
    generarNomina: {
      metodo: 'post', ruta: '/:id_pago/nomina', permiso: 'GESTIONAR',
      descripcion: 'Calcula la nómina de todos los empleados activos (sp_pago_generar_nomina).',
      mensaje: (n) => `Nómina generada: ${n} empleado(s) incluidos.`,
    },
    agregarBonificacion: {
      metodo: 'post', ruta: '/:id_pago/bonificaciones', permiso: 'GESTIONAR',
      descripcion: 'Agrega una bonificación a un empleado (sp_pago_agregar_bonificacion).',
      parametros: {
        id_empleado: { tipo: 'char', largo: 10, requerido: true },
        id_bonificacion: { tipo: 'char', largo: 10, requerido: true },
        bxe_valor: { tipo: 'decimal', precision: 10, escala: 2, minExclusivo: 0, requerido: true },
        bxe_fecha: { tipo: 'fecha' },
      },
      mensaje: 'Bonificación agregada.',
    },
    agregarDescuento: {
      metodo: 'post', ruta: '/:id_pago/descuentos', permiso: 'GESTIONAR',
      descripcion: 'Agrega un descuento a un empleado (sp_pago_agregar_descuento).',
      parametros: {
        id_empleado: { tipo: 'char', largo: 10, requerido: true },
        id_descuento: { tipo: 'char', largo: 10, requerido: true },
        dxe_valor: { tipo: 'decimal', precision: 10, escala: 2, minExclusivo: 0, requerido: true },
        dxe_fecha: { tipo: 'fecha' },
      },
      mensaje: 'Descuento agregado.',
    },
    aprobar: {
      metodo: 'post', ruta: '/:id_pago/aprobar', permiso: 'APROBAR_ROL',
      descripcion: 'Aprueba el rol de pagos.',
      mensaje: 'Rol de pagos aprobado.',
    },
    anular: {
      metodo: 'post', ruta: '/:id_pago/anular', permiso: 'APROBAR_ROL',
      descripcion: 'Anula el rol de pagos.',
      mensaje: 'Rol de pagos anulado.',
    },
  },
});
