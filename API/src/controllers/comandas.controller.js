/* =========================================================================
   CONTROLADOR · Comandas (/api/comandas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ComandasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ComandasRepository = require('../repositories/comandas.repository');

class ComandasController extends BaseController {
  constructor() {
    super(ComandasRepository.obtener());
  }
}

module.exports = new ComandasController();
