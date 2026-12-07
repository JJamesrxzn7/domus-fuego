/* =========================================================================
   CONTROLADOR · Ciudades (/api/ciudades)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CiudadesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CiudadesRepository = require('../repositories/ciudades.repository');

class CiudadesController extends BaseController {
  constructor() {
    super(CiudadesRepository.obtener());
  }
}

module.exports = new CiudadesController();
