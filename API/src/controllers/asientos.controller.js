/* =========================================================================
   CONTROLADOR · Asientos contables (/api/asientos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por AsientosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const AsientosRepository = require('../repositories/asientos.repository');

class AsientosController extends BaseController {
  constructor() {
    super(AsientosRepository.obtener());
  }
}

module.exports = new AsientosController();
