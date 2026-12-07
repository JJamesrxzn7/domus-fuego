/* =========================================================================
   REPOSITORIO · Centros de costo (tabla "centros_costos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CentrosCostosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/centros_costos.model');

class CentrosCostosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CentrosCostosRepository;
