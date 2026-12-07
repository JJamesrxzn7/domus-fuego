/* =========================================================================
   REPOSITORIO · Tipos de cuenta (tabla "tipo_cuenta")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa TipoCuentaRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/tipo_cuenta.model');

class TipoCuentaRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = TipoCuentaRepository;
