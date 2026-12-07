/* =========================================================================
   CONTROLADOR · Insumos por opción (/api/modificadoresxinsumos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ModificadoresxinsumosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ModificadoresxinsumosRepository = require('../repositories/modificadoresxinsumos.repository');

class ModificadoresxinsumosController extends BaseController {
  constructor() {
    super(ModificadoresxinsumosRepository.obtener());
  }
}

module.exports = new ModificadoresxinsumosController();
