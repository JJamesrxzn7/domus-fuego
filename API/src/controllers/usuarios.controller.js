/* =========================================================================
   CONTROLADOR · Usuarios (/api/usuarios)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por UsuariosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const UsuariosRepository = require('../repositories/usuarios.repository');
const tokens = require('../utils/tokens');

class UsuariosController extends BaseController {
  constructor() {
    super(UsuariosRepository.obtener());
  }

  /** Además del proceso en la base, invalida los tokens ya emitidos al usuario. */
  accion(nombre) {
    const manejador = super.accion(nombre);
    if (!['cerrarSesiones', 'restablecerClave'].includes(nombre)) return manejador;
    return async (req, res) => {
      await manejador(req, res); // si falla, no se revoca nada
      tokens.revocarUsuario(req.params.id_usuario);
    };
  }

  /** Si el PUT/PATCH cambió la clave (middleware hash), sus sesiones se cierran. */
  async reemplazar(req, res) {
    await super.reemplazar(req, res);
    if (req.camposProtegidos) tokens.revocarUsuario(req.params.id_usuario);
  }

  async actualizar(req, res) {
    await super.actualizar(req, res);
    if (req.camposProtegidos) tokens.revocarUsuario(req.params.id_usuario);
  }
}

module.exports = new UsuariosController();
