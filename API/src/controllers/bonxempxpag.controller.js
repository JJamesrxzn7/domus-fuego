/* =========================================================================
   CONTROLADOR · Bonificaciones en nómina (/api/bonxempxpag)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por BonxempxpagRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const BonxempxpagRepository = require('../repositories/bonxempxpag.repository');

class BonxempxpagController extends BaseController {
  constructor() {
    super(BonxempxpagRepository.obtener());
  }
}

module.exports = new BonxempxpagController();
