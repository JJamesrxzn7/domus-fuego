/* =========================================================================
   CONTROLADOR · Roles de pago (/api/pagos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por PagosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const PagosRepository = require('../repositories/pagos.repository');

class PagosController extends BaseController {
  constructor() {
    super(PagosRepository.obtener());
  }
}

module.exports = new PagosController();
