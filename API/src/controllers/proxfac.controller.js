/* =========================================================================
   CONTROLADOR · Detalle de facturas (/api/proxfac)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProxfacRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProxfacRepository = require('../repositories/proxfac.repository');

class ProxfacController extends BaseController {
  constructor() {
    super(ProxfacRepository.obtener());
  }
}

module.exports = new ProxfacController();
