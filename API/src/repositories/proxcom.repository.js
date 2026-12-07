/* =========================================================================
   REPOSITORIO · Detalle de comandas (tabla "proxcom")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProxcomRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/proxcom.model');

class ProxcomRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ProxcomRepository;
