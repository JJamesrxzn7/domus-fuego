/* =========================================================================
   CONTROLADOR · Recepciones (/api/recepciones)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por RecepcionesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const RecepcionesRepository = require('../repositories/recepciones.repository');

class RecepcionesController extends BaseController {
  constructor() {
    super(RecepcionesRepository.obtener());
  }
}

module.exports = new RecepcionesController();
