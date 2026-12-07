/* =========================================================================
   CONTROLADOR · Roles por usuario (/api/usuariosxroles)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por UsuariosxrolesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const UsuariosxrolesRepository = require('../repositories/usuariosxroles.repository');

class UsuariosxrolesController extends BaseController {
  constructor() {
    super(UsuariosxrolesRepository.obtener());
  }
}

module.exports = new UsuariosxrolesController();
