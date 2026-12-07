/* =========================================================================
   CONTROLADOR · Modificadores vendidos (/api/proxfacxmod)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProxfacxmodRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProxfacxmodRepository = require('../repositories/proxfacxmod.repository');

class ProxfacxmodController extends BaseController {
  constructor() {
    super(ProxfacxmodRepository.obtener());
  }
}

module.exports = new ProxfacxmodController();
