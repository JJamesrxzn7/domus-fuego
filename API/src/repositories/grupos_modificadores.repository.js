/* =========================================================================
   REPOSITORIO · Grupos de opciones (tabla "grupos_modificadores")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa GruposModificadoresRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/grupos_modificadores.model');

class GruposModificadoresRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = GruposModificadoresRepository;
