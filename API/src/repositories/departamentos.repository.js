/* =========================================================================
   REPOSITORIO · Departamentos (tabla "departamentos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa DepartamentosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/departamentos.model');

class DepartamentosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = DepartamentosRepository;
