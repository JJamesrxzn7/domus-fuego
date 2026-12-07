/* =========================================================================
   REPOSITORIO · Tipos de bonificación (tabla "bonificaciones")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa BonificacionesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/bonificaciones.model');

class BonificacionesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = BonificacionesRepository;
