/* =========================================================================
   REPOSITORIO · Detalle de asientos (tabla "ctaxasi")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CtaxasiRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/ctaxasi.model');

class CtaxasiRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CtaxasiRepository;
