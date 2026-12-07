/* =========================================================================
   CONTROLADOR · Auditoría (/api/log-auditoria)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por LogAuditoriaRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const LogAuditoriaRepository = require('../repositories/log_auditoria.repository');

class LogAuditoriaController extends BaseController {
  constructor() {
    super(LogAuditoriaRepository.obtener());
  }
}

module.exports = new LogAuditoriaController();
