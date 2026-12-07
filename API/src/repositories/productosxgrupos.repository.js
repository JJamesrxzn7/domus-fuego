/* =========================================================================
   REPOSITORIO · Opciones por producto (tabla "productosxgrupos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProductosxgruposRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/productosxgrupos.model');

class ProductosxgruposRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ProductosxgruposRepository;
