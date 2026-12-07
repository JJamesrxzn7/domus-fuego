/* =========================================================================
   CONTROLADOR · Tipos de bonificación (/api/bonificaciones)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por BonificacionesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const BonificacionesRepository = require('../repositories/bonificaciones.repository');

class BonificacionesController extends BaseController {
  constructor() {
    super(BonificacionesRepository.obtener());
  }
}

module.exports = new BonificacionesController();
