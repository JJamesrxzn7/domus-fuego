/* =========================================================================
   CONTROLADOR · Insumos (/api/insumos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por InsumosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const InsumosRepository = require('../repositories/insumos.repository');

class InsumosController extends BaseController {
  constructor() {
    super(InsumosRepository.obtener());
  }
}

module.exports = new InsumosController();
