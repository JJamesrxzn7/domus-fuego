/* =========================================================================
   REPOSITORIO · Cargas familiares (tabla "cargas")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CargasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/cargas.model');

class CargasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CargasRepository;
