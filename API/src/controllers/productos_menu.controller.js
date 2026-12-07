/* =========================================================================
   CONTROLADOR · Platos y bebidas (/api/productos-menu)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProductosMenuRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProductosMenuRepository = require('../repositories/productos_menu.repository');

class ProductosMenuController extends BaseController {
  constructor() {
    super(ProductosMenuRepository.obtener());
  }
}

module.exports = new ProductosMenuController();
