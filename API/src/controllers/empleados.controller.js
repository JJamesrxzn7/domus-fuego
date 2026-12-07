/* =========================================================================
   CONTROLADOR · Empleados (/api/empleados)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por EmpleadosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const EmpleadosRepository = require('../repositories/empleados.repository');

class EmpleadosController extends BaseController {
  constructor() {
    super(EmpleadosRepository.obtener());
  }
}

module.exports = new EmpleadosController();
