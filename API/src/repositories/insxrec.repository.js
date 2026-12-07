/* =========================================================================
   REPOSITORIO · Detalle de recepciones (tabla "insxrec")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa InsxrecRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/insxrec.model');

class InsxrecRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = InsxrecRepository;
