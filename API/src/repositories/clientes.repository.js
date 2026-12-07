/* =========================================================================
   REPOSITORIO · Clientes (tabla "clientes")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ClientesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/clientes.model');

class ClientesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ClientesRepository;
