/* =========================================================================
   CONTROLADOR · Facturas (/api/facturas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por FacturasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const FacturasRepository = require('../repositories/facturas.repository');

class FacturasController extends BaseController {
  constructor() {
    super(FacturasRepository.obtener());
  }
}

module.exports = new FacturasController();
