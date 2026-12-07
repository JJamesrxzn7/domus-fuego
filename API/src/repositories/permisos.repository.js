/* =========================================================================
   REPOSITORIO · Permisos (tabla "permisos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa PermisosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/permisos.model');

class PermisosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = PermisosRepository;
