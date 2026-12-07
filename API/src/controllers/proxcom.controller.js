/* =========================================================================
   CONTROLADOR · Detalle de comandas (/api/proxcom)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProxcomRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProxcomRepository = require('../repositories/proxcom.repository');

class ProxcomController extends BaseController {
  constructor() {
    super(ProxcomRepository.obtener());
  }
}

module.exports = new ProxcomController();
