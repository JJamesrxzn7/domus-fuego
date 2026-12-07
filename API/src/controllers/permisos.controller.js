/* =========================================================================
   CONTROLADOR · Permisos (/api/permisos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por PermisosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const PermisosRepository = require('../repositories/permisos.repository');

class PermisosController extends BaseController {
  constructor() {
    super(PermisosRepository.obtener());
  }
}

module.exports = new PermisosController();
