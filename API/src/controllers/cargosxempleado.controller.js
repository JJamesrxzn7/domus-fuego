/* =========================================================================
   CONTROLADOR · Cargos por empleado (/api/cargosxempleado)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CargosxempleadoRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CargosxempleadoRepository = require('../repositories/cargosxempleado.repository');

class CargosxempleadoController extends BaseController {
  constructor() {
    super(CargosxempleadoRepository.obtener());
  }
}

module.exports = new CargosxempleadoController();
