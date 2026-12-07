/* =========================================================================
   REPOSITORIO · Proveedores (tabla "proveedores")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProveedoresRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/proveedores.model');

class ProveedoresRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ProveedoresRepository;
