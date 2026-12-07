/* =========================================================================
   CONTROLADOR · Nómina por empleado (/api/pagxemp)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por PagxempRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const PagxempRepository = require('../repositories/pagxemp.repository');

class PagxempController extends BaseController {
  constructor() {
    super(PagxempRepository.obtener());
  }
}

module.exports = new PagxempController();
