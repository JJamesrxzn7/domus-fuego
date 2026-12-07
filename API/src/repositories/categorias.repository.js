/* =========================================================================
   REPOSITORIO · Categorías (tabla "categorias")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CategoriasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/categorias.model');

class CategoriasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CategoriasRepository;
