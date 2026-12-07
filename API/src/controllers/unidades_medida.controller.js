/* =========================================================================
   CONTROLADOR · Unidades de medida (/api/unidades-medida)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por UnidadesMedidaRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const UnidadesMedidaRepository = require('../repositories/unidades_medida.repository');

class UnidadesMedidaController extends BaseController {
  constructor() {
    super(UnidadesMedidaRepository.obtener());
  }
}

module.exports = new UnidadesMedidaController();
