/* =========================================================================
   CONTROLADOR · Kárdex (/api/movimientos-inventario)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por MovimientosInventarioRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const MovimientosInventarioRepository = require('../repositories/movimientos_inventario.repository');

class MovimientosInventarioController extends BaseController {
  constructor() {
    super(MovimientosInventarioRepository.obtener());
  }
}

module.exports = new MovimientosInventarioController();
