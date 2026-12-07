/* =========================================================================
   CONTROLADOR · Detalle de compras (/api/insxoc)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por InsxocRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const InsxocRepository = require('../repositories/insxoc.repository');

class InsxocController extends BaseController {
  constructor() {
    super(InsxocRepository.obtener());
  }
}

module.exports = new InsxocController();
