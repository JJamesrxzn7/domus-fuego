/* =========================================================================
   CONTROLADOR · Reservas (/api/reservas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ReservasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ReservasRepository = require('../repositories/reservas.repository');

class ReservasController extends BaseController {
  constructor() {
    super(ReservasRepository.obtener());
  }
}

module.exports = new ReservasController();
