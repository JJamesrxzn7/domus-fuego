/* =========================================================================
   CONTROLADOR · Detalle de ajustes (/api/insxaju)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por InsxajuRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const InsxajuRepository = require('../repositories/insxaju.repository');

class InsxajuController extends BaseController {
  constructor() {
    super(InsxajuRepository.obtener());
  }
}

module.exports = new InsxajuController();
