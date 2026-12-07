/* =========================================================================
   REPOSITORIO · Cargos (tabla "cargos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CargosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/cargos.model');

class CargosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CargosRepository;
