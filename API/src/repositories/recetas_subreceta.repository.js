/* =========================================================================
   REPOSITORIO · Recetas de sub-recetas (tabla "recetas_subreceta")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa RecetasSubrecetaRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/recetas_subreceta.model');

class RecetasSubrecetaRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = RecetasSubrecetaRepository;
