/* =========================================================================
   REPOSITORIO · Kárdex (tabla "movimientos_inventario")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa MovimientosInventarioRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/movimientos_inventario.model');

class MovimientosInventarioRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = MovimientosInventarioRepository;
