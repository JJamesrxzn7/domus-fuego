/* =========================================================================
   REPOSITORIO · Nómina por empleado (tabla "pagxemp")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa PagxempRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/pagxemp.model');

class PagxempRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = PagxempRepository;
