/* =========================================================================
   CONTROLADOR · Conversiones de unidad (/api/conversiones-um)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ConversionesUmRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ConversionesUmRepository = require('../repositories/conversiones_um.repository');

class ConversionesUmController extends BaseController {
  constructor() {
    super(ConversionesUmRepository.obtener());
  }
}

module.exports = new ConversionesUmController();
