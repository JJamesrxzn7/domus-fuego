/* =========================================================================
   CONTROLADOR · Detalle de recepciones (/api/insxrec)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por InsxrecRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const InsxrecRepository = require('../repositories/insxrec.repository');

class InsxrecController extends BaseController {
  constructor() {
    super(InsxrecRepository.obtener());
  }
}

module.exports = new InsxrecController();
