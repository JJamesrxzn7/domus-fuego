/* =========================================================================
   REPOSITORIO · Parámetros del sistema (tabla "parametros")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ParametrosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/parametros.model');

class ParametrosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ParametrosRepository;
