/* =========================================================================
   REPOSITORIO · Auditoría (tabla "log_auditoria")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa LogAuditoriaRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/log_auditoria.model');

class LogAuditoriaRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }
}

module.exports = LogAuditoriaRepository;
