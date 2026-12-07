/* =========================================================================
   CONTROLADOR · Lotes (/api/lotes-insumos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por LotesInsumosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const LotesInsumosRepository = require('../repositories/lotes_insumos.repository');

class LotesInsumosController extends BaseController {
  constructor() {
    super(LotesInsumosRepository.obtener());
  }
}

module.exports = new LotesInsumosController();
