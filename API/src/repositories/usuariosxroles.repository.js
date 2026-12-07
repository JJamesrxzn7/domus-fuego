/* =========================================================================
   REPOSITORIO · Roles por usuario (tabla "usuariosxroles")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa UsuariosxrolesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/usuariosxroles.model');

class UsuariosxrolesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = UsuariosxrolesRepository;
