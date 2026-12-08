/* =========================================================================
   REPOSITORIO DE AUTENTICACIÓN (Repository + Singleton)
   El login, el cambio de clave y los permisos viven en PostgreSQL
   (sp_login con bcrypt/pgcrypto y bloqueo a los 5 intentos,
   fn_usuario_tiene_permiso). Aquí solo se llaman, con parámetros.
   ========================================================================= */
'use strict';

const Database = require('../models/database');
const ErrorApi = require('../utils/ErrorApi');

let instancia = null;

class AuthRepository {
  constructor() {
    if (instancia) return instancia;
    this.db = Database.obtener();
    instancia = this;
  }

  static obtener() {
    return instancia || new AuthRepository();
  }

  /** Valida usuario y clave en la base. Devuelve { ok, mensaje, ...perfil }. */
  async login(usuario, clave, ip) {
    return this.db.transaccion({ ip }, async (tx) => {
      const [fila] = await tx.$queryRaw`select sp_login(${usuario}::varchar, ${clave}::varchar, ${ip}::varchar) as r`;
      return fila.r;
    });
  }

  /**
   * Registro de cuenta desde la pantalla de ingreso. Solo pueden registrarse
   * personas que ya son EMPLEADOS activos (se identifican con su cédula):
   *  - Si el empleado ya tiene usuario pero aún sin clave (por ejemplo, el
   *    usuario `admin` de los datos semilla), se ACTIVA esa cuenta con la
   *    clave elegida y conserva sus roles.
   *  - Si no tiene usuario, se crea uno SIN ROLES: puede ingresar, pero no ve
   *    ningún módulo hasta que el administrador le asigne un rol.
   *  - Si ya tiene una cuenta con clave, se rechaza (la clave la restablece
   *    el administrador).
   * Todo ocurre en una transacción, con la fila del empleado bloqueada.
   */
  async registrar({ cedula, usuario, clave }, ip) {
    return this.db.transaccion({ ip }, async (tx) => {
      const [emp] = await tx.$queryRaw`
        select id_empleado, estado_emp, trim(emp_nombre1 || ' ' || emp_apellido1) as nombre
          from empleados where emp_cedula = ${cedula}::varchar for update`;
      if (!emp || emp.estado_emp !== 'ACT') {
        throw ErrorApi.solicitud('No hay un empleado activo con esa cédula. Pide a Talento humano que te registre primero.', {
          codigo: 'VALIDACION', campo: 'cedula', errores: [{ campo: 'cedula', mensaje: 'No hay un empleado activo con esa cédula.' }],
        });
      }
      const [cuenta] = await tx.$queryRaw`
        select id_usuario, usr_username, estado_usr, (usr_passwordhash is not null) as tiene_clave
          from usuarios where id_empleado = ${emp.id_empleado}::char(10) for update`;

      if (cuenta) {
        if (cuenta.tiene_clave || cuenta.estado_usr !== 'ACT') {
          throw ErrorApi.conflicto('Esta persona ya tiene una cuenta. Si olvidaste la clave, pide al administrador que la restablezca.', { codigo: 'CUENTA_EXISTE', campo: 'cedula' });
        }
        // Activación: el usuario ya existía (con sus roles), solo faltaba la clave.
        // Además de la cédula (un dato que otros pueden conocer) se exige el nombre
        // de usuario que asignó el administrador: así nadie activa la cuenta de
        // otra persona —y se queda con sus permisos— solo sabiendo su cédula.
        if (String(usuario || '').trim().toLowerCase() !== String(cuenta.usr_username).trim().toLowerCase()) {
          throw ErrorApi.solicitud('Tu cuenta ya fue creada por el administrador: escribe el nombre de usuario que te asignó.', {
            codigo: 'VALIDACION', campo: 'usuario', errores: [{ campo: 'usuario', mensaje: 'Usa el nombre de usuario que te asignó el administrador.' }],
          });
        }
        await tx.$executeRaw`select sp_usuario_establecer_clave(${cuenta.usr_username}::varchar, ${clave}::varchar, false, ${cuenta.id_usuario}::char(10))`;
        return { usuario: cuenta.usr_username, nombre: emp.nombre, activada: true };
      }

      const [ocupado] = await tx.$queryRaw`select 1 as x from usuarios where usr_username = ${usuario}::varchar`;
      if (ocupado) {
        throw ErrorApi.conflicto('Ese nombre de usuario ya está en uso. Elige otro.', {
          codigo: 'DUPLICADO', campo: 'usuario', errores: [{ campo: 'usuario', mensaje: 'Ya está en uso.' }],
        });
      }
      const [nuevo] = await tx.$queryRaw`
        select sp_usuario_crear(${emp.id_empleado}::char(10), ${usuario}::varchar, ${clave}::varchar, array[]::varchar[]) as id`;
      // sp_usuario_crear pide cambio de clave (pensado para claves temporales);
      // aquí la persona eligió su propia clave, así que no hace falta.
      await tx.$executeRaw`select sp_usuario_establecer_clave(${usuario}::varchar, ${clave}::varchar, false, ${nuevo.id}::char(10))`;
      return { usuario, nombre: emp.nombre, activada: false };
    });
  }

  async logout(idUsuario, ip) {
    await this.db.transaccion({ usuario: idUsuario, ip }, (tx) =>
      tx.$executeRaw`select sp_logout(${idUsuario}::char(10), ${ip}::varchar)`);
  }

  async cambiarClave(idUsuario, actual, nueva, ip) {
    await this.db.transaccion({ usuario: idUsuario, ip }, (tx) =>
      tx.$executeRaw`select sp_cambiar_clave(${idUsuario}::char(10), ${actual}::varchar, ${nueva}::varchar)`);
  }

  async perfil(idUsuario) {
    const [fila] = await this.db.prisma.$queryRaw`select fn_usuario_perfil(${idUsuario}::char(10)) as p`;
    return fila?.p || null;
  }

  /** Estado actual de la cuenta: se revisa en cada petición autenticada. */
  async estadoCuenta(idUsuario) {
    return this.db.prisma.usuarios.findUnique({
      where: { id_usuario: idUsuario },
      select: { estado_usr: true, usr_requierecambioclave: true, usr_fechacambioclave: true },
    });
  }

  async tienePermiso(idUsuario, modulo, accion) {
    const [fila] = await this.db.prisma.$queryRaw`
      select fn_usuario_tiene_permiso(${idUsuario}::char(10), ${modulo}::varchar, ${accion}::varchar) as ok`;
    return Boolean(fila?.ok);
  }

  /** ¿Tiene al menos un permiso activo (en cualquier módulo)? Una cuenta recién registrada no tiene ninguno. */
  async tieneAlgunPermiso(idUsuario) {
    const [fila] = await this.db.prisma.$queryRaw`
      select exists (
        select 1 from usuariosxroles uxr
          join roles r on r.id_rol = uxr.id_rol and r.estado_rol = 'ACT'
          join rolesxpermisos rxp on rxp.id_rol = r.id_rol and rxp.estado_rxp = 'ACT'
          join permisos p on p.id_permiso = rxp.id_permiso and p.estado_prm = 'ACT'
         where uxr.id_usuario = ${idUsuario}::char(10) and uxr.estado_uxr = 'ACT') as ok`;
    return Boolean(fila?.ok);
  }

  /** Lista de permisos { MODULO: [ACCIONES] } para que el frontend arme su menú. */
  async permisos(idUsuario) {
    const filas = await this.db.prisma.$queryRaw`
      select distinct p.prm_modulo as modulo, p.prm_accion as accion
        from usuariosxroles uxr
        join roles r on r.id_rol = uxr.id_rol and r.estado_rol = 'ACT'
        join rolesxpermisos rxp on rxp.id_rol = r.id_rol and rxp.estado_rxp = 'ACT'
        join permisos p on p.id_permiso = rxp.id_permiso and p.estado_prm = 'ACT'
       where uxr.id_usuario = ${idUsuario}::char(10) and uxr.estado_uxr = 'ACT'
       order by 1, 2`;
    const salida = {};
    for (const { modulo, accion } of filas) (salida[modulo.trim()] ||= []).push(accion.trim());
    return salida;
  }
}

module.exports = AuthRepository;
