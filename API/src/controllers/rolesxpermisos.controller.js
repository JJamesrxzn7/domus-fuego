/* =========================================================================
   CONTROLADOR · Permisos por rol (/api/rolesxpermisos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por RolesxpermisosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const RolesxpermisosRepository = require('../repositories/rolesxpermisos.repository');

class RolesxpermisosController extends BaseController {
  constructor() {
    super(RolesxpermisosRepository.obtener());
  }
}

module.exports = new RolesxpermisosController();
