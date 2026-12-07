/* =========================================================================
   CONTROLADOR · Clientes (/api/clientes)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ClientesRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ClientesRepository = require('../repositories/clientes.repository');

class ClientesController extends BaseController {
  constructor() {
    super(ClientesRepository.obtener());
  }
}

module.exports = new ClientesController();
