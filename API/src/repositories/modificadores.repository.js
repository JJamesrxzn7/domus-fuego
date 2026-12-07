/* =========================================================================
   REPOSITORIO · Opciones (modificadores) (tabla "modificadores")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ModificadoresRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/modificadores.model');

class ModificadoresRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ModificadoresRepository;
