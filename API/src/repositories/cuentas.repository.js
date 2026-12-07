/* =========================================================================
   REPOSITORIO · Plan de cuentas (tabla "cuentas")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CuentasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/cuentas.model');

class CuentasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CuentasRepository;
