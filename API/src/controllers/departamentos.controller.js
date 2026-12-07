/* =========================================================================
   CONTROLADOR · Departamentos (/api/departamentos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por DepartamentosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const DepartamentosRepository = require('../repositories/departamentos.repository');

class DepartamentosController extends BaseController {
  constructor() {
    super(DepartamentosRepository.obtener());
  }
}

module.exports = new DepartamentosController();
