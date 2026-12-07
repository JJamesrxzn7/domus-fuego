/* =========================================================================
   REPOSITORIO · Conversiones de unidad (tabla "conversiones_um")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ConversionesUmRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/conversiones_um.model');

class ConversionesUmRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ConversionesUmRepository;
