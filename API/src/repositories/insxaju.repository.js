/* =========================================================================
   REPOSITORIO · Detalle de ajustes (tabla "insxaju")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa InsxajuRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/insxaju.model');

class InsxajuRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = InsxajuRepository;
