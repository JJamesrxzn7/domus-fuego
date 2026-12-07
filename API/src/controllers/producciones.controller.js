/* =========================================================================
   CONTROLADOR · Producción interna (/api/producciones)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProduccionesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProduccionesRepository = require('../repositories/producciones.repository');

class ProduccionesController extends BaseController {
  constructor() {
    super(ProduccionesRepository.obtener());
  }
}

module.exports = new ProduccionesController();
