/* =========================================================================
   CONTROLADOR · Detalle de asientos (/api/ctaxasi)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CtaxasiRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CtaxasiRepository = require('../repositories/ctaxasi.repository');

class CtaxasiController extends BaseController {
  constructor() {
    super(CtaxasiRepository.obtener());
  }
}

module.exports = new CtaxasiController();
