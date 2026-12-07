/* =========================================================================
   CONTROLADOR · Órdenes de compra (/api/compras)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ComprasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ComprasRepository = require('../repositories/compras.repository');

class ComprasController extends BaseController {
  constructor() {
    super(ComprasRepository.obtener());
  }
}

module.exports = new ComprasController();
