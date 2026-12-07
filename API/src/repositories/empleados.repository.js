/* =========================================================================
   REPOSITORIO · Empleados (tabla "empleados")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa EmpleadosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/empleados.model');

class EmpleadosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = EmpleadosRepository;
