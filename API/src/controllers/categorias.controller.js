/* =========================================================================
   CONTROLADOR · Categorías (/api/categorias)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CategoriasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CategoriasRepository = require('../repositories/categorias.repository');

class CategoriasController extends BaseController {
  constructor() {
    super(CategoriasRepository.obtener());
  }
}

module.exports = new CategoriasController();
