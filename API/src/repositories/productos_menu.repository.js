/* =========================================================================
   REPOSITORIO · Platos y bebidas (tabla "productos_menu")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProductosMenuRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/productos_menu.model');

class ProductosMenuRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ProductosMenuRepository;
