/* =========================================================================
   CONTROLADOR · Bancos (/api/bancos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por BancosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const BancosRepository = require('../repositories/bancos.repository');

class BancosController extends BaseController {
  constructor() {
    super(BancosRepository.obtener());
  }
}

module.exports = new BancosController();
