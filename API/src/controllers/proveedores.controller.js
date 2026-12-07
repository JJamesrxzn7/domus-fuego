/* =========================================================================
   CONTROLADOR · Proveedores (/api/proveedores)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProveedoresRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProveedoresRepository = require('../repositories/proveedores.repository');

class ProveedoresController extends BaseController {
  constructor() {
    super(ProveedoresRepository.obtener());
  }
}

module.exports = new ProveedoresController();
