/* =========================================================================
   MODELO · Usuarios (tabla "usuarios")
   Módulo: Seguridad · permisos SEGURIDAD
   Accesos al sistema. Cada usuario es un empleado con uno o más roles.
   Columnas, tipos y reglas tomados del esquema real de PostgreSQL.
   ========================================================================= */
'use strict';

const Modelo = require('./Modelo');

module.exports = new Modelo({
  tabla: 'usuarios',
  ruta: 'usuarios',
  titulo: 'Usuarios',
  modulo: 'SEGURIDAD',
  permisoVer: 'ADMINISTRAR',
  permisoEditar: 'ADMINISTRAR',
  pk: ['id_usuario'],
  crear: false, // se crea con su proceso (ver acciones)
  editar: true,
  eliminar: 'logico',
  soloLectura: ['id_empleado', 'usr_username', 'auth_uid', 'usr_intentosfallidos', 'usr_ultimoacceso', 'usr_fechacambioclave'],
  ocultas: ['usr_passwordhash', 'usr_tokenrecuperacion'],
  busqueda: ['id_usuario', 'usr_username'],
  etiqueta: ['usr_username'], // columnas que forman el nombre legible del registro
  orden: [['usr_username', 'asc']],
  columnaFecha: null,
  condicion: null,
  padre: null,
  columnas: {
    id_usuario: { tipo: 'char', largo: 10, requerido: true, defecto: true, generado: true, pk: true },
    id_empleado: { tipo: 'char', largo: 10, requerido: true, fk: { tabla: 'empleados', columna: 'id_empleado' } },
    auth_uid: { tipo: 'uuid' },
    usr_username: { tipo: 'varchar', largo: 50, requerido: true },
    usr_passwordhash: { tipo: 'varchar', largo: 255 },
    usr_intentosfallidos: { tipo: 'entero', requerido: true, defecto: true, min: 0 },
    usr_ultimoacceso: { tipo: 'fechahora' },
    usr_requierecambioclave: { tipo: 'bool', requerido: true, defecto: true },
    usr_fechacambioclave: { tipo: 'fechahora' },
    usr_tokenrecuperacion: { tipo: 'varchar', largo: 255 },
    estado_usr: { tipo: 'char', largo: 3, requerido: true, defecto: true, valores: ['ACT', 'INA', 'BLO'] },
  },
  acciones: {
    registrar: {
      metodo: 'post', ruta: '/', permiso: 'ADMINISTRAR', crea: true,
      descripcion: 'Crea un usuario para un empleado con clave temporal y roles (sp_usuario_crear; la base guarda la clave con bcrypt).',
      parametros: {
        id_empleado: { tipo: 'char', largo: 10, requerido: true },
        usr_username: { tipo: 'varchar', largo: 50, requerido: true, patron: '^[a-z0-9._-]{3,30}$', mensajePatron: 'De 3 a 30 caracteres: minúsculas, números, punto o guion.' },
        clave: { tipo: 'varchar', largo: 72, requerido: true },
        roles: { tipo: 'lista', requerido: true, minimo: 1, mensajeMinimo: 'Elige al menos un rol.', largoElemento: 10 },
      },
      mensaje: 'Usuario creado. Deberá cambiar la clave en su primer ingreso.',
    },
    restablecerClave: {
      metodo: 'post', ruta: '/:id_usuario/restablecer-clave', permiso: 'ADMINISTRAR',
      descripcion: 'Pone una clave temporal; el usuario deberá cambiarla y sus sesiones se cierran.',
      parametros: {
        clave: { tipo: 'varchar', largo: 72, requerido: true },
      },
      mensaje: 'Clave restablecida. El usuario deberá cambiarla al ingresar.',
    },
    desbloquear: {
      metodo: 'post', ruta: '/:id_usuario/desbloquear', permiso: 'ADMINISTRAR',
      descripcion: 'Desbloquea un usuario bloqueado por intentos fallidos.',
      mensaje: 'Usuario desbloqueado.',
    },
    cerrarSesiones: {
      metodo: 'post', ruta: '/:id_usuario/cerrar-sesiones', permiso: 'ADMINISTRAR',
      descripcion: 'Invalida todos los tokens emitidos al usuario hasta ahora.',
      mensaje: 'Se cerraron las sesiones del usuario.',
    },
  },
});
