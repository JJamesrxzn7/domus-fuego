/* =========================================================================
   REPOSITORIO · Unidades de medida (tabla "unidades_medida")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa UnidadesMedidaRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/unidades_medida.model');

class UnidadesMedidaRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = UnidadesMedidaRepository;
