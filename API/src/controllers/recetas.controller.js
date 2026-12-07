/* =========================================================================
   CONTROLADOR · Recetas (/api/recetas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por RecetasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const RecetasRepository = require('../repositories/recetas.repository');

class RecetasController extends BaseController {
  constructor() {
    super(RecetasRepository.obtener());
  }
}

module.exports = new RecetasController();
