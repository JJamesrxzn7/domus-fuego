/* =========================================================================
   CONTROLADOR · Tipos de cuenta (/api/tipo-cuenta)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por TipoCuentaRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const TipoCuentaRepository = require('../repositories/tipo_cuenta.repository');

class TipoCuentaController extends BaseController {
  constructor() {
    super(TipoCuentaRepository.obtener());
  }
}

module.exports = new TipoCuentaController();
