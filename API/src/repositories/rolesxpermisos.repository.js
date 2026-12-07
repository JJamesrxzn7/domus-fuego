/* =========================================================================
   REPOSITORIO · Permisos por rol (tabla "rolesxpermisos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa RolesxpermisosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/rolesxpermisos.model');

class RolesxpermisosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = RolesxpermisosRepository;
