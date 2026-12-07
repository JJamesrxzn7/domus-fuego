/* =========================================================================
   CONTROLADOR · Ajustes de inventario (/api/ajustes)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por AjustesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const AjustesRepository = require('../repositories/ajustes.repository');

class AjustesController extends BaseController {
  constructor() {
    super(AjustesRepository.obtener());
  }
}

module.exports = new AjustesController();
