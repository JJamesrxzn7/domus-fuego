/* =========================================================================
   CONTROLADOR · Roles (/api/roles)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por RolesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const RolesRepository = require('../repositories/roles.repository');

class RolesController extends BaseController {
  constructor() {
    super(RolesRepository.obtener());
  }
}

module.exports = new RolesController();
