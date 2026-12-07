/* =========================================================================
   REPOSITORIO · Descuentos en nómina (tabla "desxempxpag")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa DesxempxpagRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/desxempxpag.model');

class DesxempxpagRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = DesxempxpagRepository;
