/* =========================================================================
   REPOSITORIO · Insumos por opción (tabla "modificadoresxinsumos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ModificadoresxinsumosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/modificadoresxinsumos.model');

class ModificadoresxinsumosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ModificadoresxinsumosRepository;
