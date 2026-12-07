/* =========================================================================
   REPOSITORIO · Tipos de descuento (tabla "descuentos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa DescuentosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/descuentos.model');

class DescuentosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = DescuentosRepository;
