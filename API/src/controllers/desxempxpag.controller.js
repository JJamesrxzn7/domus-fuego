/* =========================================================================
   CONTROLADOR · Descuentos en nómina (/api/desxempxpag)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por DesxempxpagRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const DesxempxpagRepository = require('../repositories/desxempxpag.repository');

class DesxempxpagController extends BaseController {
  constructor() {
    super(DesxempxpagRepository.obtener());
  }
}

module.exports = new DesxempxpagController();
