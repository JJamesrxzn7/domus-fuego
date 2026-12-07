/* =========================================================================
   CONTROLADOR · Parámetros del sistema (/api/parametros)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ParametrosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ParametrosRepository = require('../repositories/parametros.repository');

class ParametrosController extends BaseController {
  constructor() {
    super(ParametrosRepository.obtener());
  }
}

module.exports = new ParametrosController();
