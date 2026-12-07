/* =========================================================================
   CONTROLADOR · Plan de cuentas (/api/cuentas)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por CuentasRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const CuentasRepository = require('../repositories/cuentas.repository');

class CuentasController extends BaseController {
  constructor() {
    super(CuentasRepository.obtener());
  }
}

module.exports = new CuentasController();
