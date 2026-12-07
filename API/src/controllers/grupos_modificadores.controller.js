/* =========================================================================
   CONTROLADOR · Grupos de opciones (/api/grupos-modificadores)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por GruposModificadoresRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const GruposModificadoresRepository = require('../repositories/grupos_modificadores.repository');

class GruposModificadoresController extends BaseController {
  constructor() {
    super(GruposModificadoresRepository.obtener());
  }
}

module.exports = new GruposModificadoresController();
