/* =========================================================================
   CONTROLADOR · Centros de costo (/api/centros-costos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CentrosCostosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CentrosCostosRepository = require('../repositories/centros_costos.repository');

class CentrosCostosController extends BaseController {
  constructor() {
    super(CentrosCostosRepository.obtener());
  }
}

module.exports = new CentrosCostosController();
