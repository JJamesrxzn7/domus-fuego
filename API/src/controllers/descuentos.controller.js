/* =========================================================================
   CONTROLADOR · Tipos de descuento (/api/descuentos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por DescuentosRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const DescuentosRepository = require('../repositories/descuentos.repository');

class DescuentosController extends BaseController {
  constructor() {
    super(DescuentosRepository.obtener());
  }
}

module.exports = new DescuentosController();
