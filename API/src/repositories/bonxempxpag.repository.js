/* =========================================================================
   REPOSITORIO · Bonificaciones en nómina (tabla "bonxempxpag")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa BonxempxpagRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/bonxempxpag.model');

class BonxempxpagRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = BonxempxpagRepository;
