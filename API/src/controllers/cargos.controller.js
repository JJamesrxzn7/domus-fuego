/* =========================================================================
   CONTROLADOR · Cargos (/api/cargos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CargosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CargosRepository = require('../repositories/cargos.repository');

class CargosController extends BaseController {
  constructor() {
    super(CargosRepository.obtener());
  }
}

module.exports = new CargosController();
