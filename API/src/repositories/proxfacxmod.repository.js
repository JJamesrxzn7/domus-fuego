/* =========================================================================
   REPOSITORIO · Modificadores vendidos (tabla "proxfacxmod")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProxfacxmodRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/proxfacxmod.model');

class ProxfacxmodRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = ProxfacxmodRepository;
