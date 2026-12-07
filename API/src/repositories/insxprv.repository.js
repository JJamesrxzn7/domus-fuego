/* =========================================================================
   REPOSITORIO · Insumos por proveedor (tabla "insxprv")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa InsxprvRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/insxprv.model');

class InsxprvRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = InsxprvRepository;
