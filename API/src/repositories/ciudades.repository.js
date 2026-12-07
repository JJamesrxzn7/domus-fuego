/* =========================================================================
   REPOSITORIO · Ciudades (tabla "ciudades")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CiudadesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/ciudades.model');

class CiudadesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CiudadesRepository;
