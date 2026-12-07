/* =========================================================================
   CONTROLADOR · Insumos por proveedor (/api/insxprv)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por InsxprvRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const InsxprvRepository = require('../repositories/insxprv.repository');

class InsxprvController extends BaseController {
  constructor() {
    super(InsxprvRepository.obtener());
  }
}

module.exports = new InsxprvController();
