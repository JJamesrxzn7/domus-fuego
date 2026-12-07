/* =========================================================================
   REPOSITORIO · Cargos por empleado (tabla "cargosxempleado")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa CargosxempleadoRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/cargosxempleado.model');

class CargosxempleadoRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = CargosxempleadoRepository;
