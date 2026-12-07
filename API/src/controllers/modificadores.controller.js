/* =========================================================================
   CONTROLADOR · Opciones (modificadores) (/api/modificadores)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ModificadoresRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ModificadoresRepository = require('../repositories/modificadores.repository');

class ModificadoresController extends BaseController {
  constructor() {
    super(ModificadoresRepository.obtener());
  }
}

module.exports = new ModificadoresController();
