/* =========================================================================
   CONTROLADOR · Opciones por producto (/api/productosxgrupos)
   Hereda de BaseController las respuestas JSON estándar y los códigos
   HTTP. No contiene SQL: todo pasa por ProductosxgruposRepository.
   ========================================================================= */
'use strict';

const BaseController = require('./BaseController');
const ProductosxgruposRepository = require('../repositories/productosxgrupos.repository');

class ProductosxgruposController extends BaseController {
  constructor() {
    super(ProductosxgruposRepository.obtener());
  }
}

module.exports = new ProductosxgruposController();
