/* =========================================================================
   REPOSITORIO · Usuarios (tabla "usuarios")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa UsuariosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/usuarios.model');
const ErrorApi = require('../utils/ErrorApi');
const { problemaClave } = require('../middlewares/hash');

class UsuariosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Crea un usuario para un empleado con clave temporal y roles (sp_usuario_crear; la base guarda la clave con bcrypt). */
  async registrar(params, datos, contexto) {
    const problema = problemaClave(datos.clave); if (problema) throw ErrorApi.solicitud(problema, { codigo: 'VALIDACION', campo: 'clave' });
    return this.procedimiento(
      "select sp_usuario_crear($1::char(10), $2::varchar, $3::varchar, (select coalesce(array_agg(r.rol_nombre), array[]::varchar[]) from roles r where r.id_rol = any($4::char(10)[]) and r.estado_rol = 'ACT'), $5::char(10))",
      [datos.id_empleado, datos.usr_username, datos.clave, datos.roles, contexto.usuario],
      contexto,
    );
  }

  /** Pone una clave temporal; el usuario deberá cambiarla y sus sesiones se cierran. */
  async restablecerClave(params, datos, contexto) {
    const problema = problemaClave(datos.clave); if (problema) throw ErrorApi.solicitud(problema, { codigo: 'VALIDACION', campo: 'clave' });
    await this.obtenerPorId(params);
    return this.procedimiento(
      'select sp_usuario_establecer_clave((select usr_username from usuarios where id_usuario = $1::char(10)), $2::varchar, true, $3::char(10))',
      [params.id_usuario, datos.clave, contexto.usuario],
      contexto,
    );
  }

  /** Desbloquea un usuario bloqueado por intentos fallidos. */
  async desbloquear(params, datos, contexto) {
    return this.db.transaccion(contexto, async (tx) => {
      const r = await tx.usuarios.updateMany({
        where: { id_usuario: params.id_usuario, estado_usr: 'BLO' },
        data: { estado_usr: 'ACT', usr_intentosfallidos: 0 },
      });
      if (r.count === 0) throw ErrorApi.conflicto('El usuario no está bloqueado.');
      return null;
    });
  }

  /** Invalida todos los tokens emitidos al usuario hasta ahora. */
  async cerrarSesiones(params, datos, contexto) {
    await this.obtenerPorId(params);
    return null;
  }
}

module.exports = UsuariosRepository;
