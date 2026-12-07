/* =========================================================================
   CONTROLADOR · Cargas familiares (/api/cargas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CargasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CargasRepository = require('../repositories/cargas.repository');

class CargasController extends BaseController {
  constructor() {
    super(CargasRepository.obtener());
  }
}

module.exports = new CargasController();
