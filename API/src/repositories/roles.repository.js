/* =========================================================================
   REPOSITORIO · Roles (tabla "roles")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa RolesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/roles.model');

class RolesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = RolesRepository;
