/* =========================================================================
   CONTROLADOR · Recetas de sub-recetas (/api/recetas-subreceta)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por RecetasSubrecetaRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const RecetasSubrecetaRepository = require('../repositories/recetas_subreceta.repository');

class RecetasSubrecetaController extends BaseController {
  constructor() {
    super(RecetasSubrecetaRepository.obtener());
  }
}

module.exports = new RecetasSubrecetaController();
