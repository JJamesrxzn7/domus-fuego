/* =========================================================================
   REPOSITORIO · Comandas (tabla "comandas")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ComandasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/comandas.model');

class ComandasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Marca la comanda en preparación. */
  async preparar(params, datos, contexto) {
    return this.procedimiento(
      "select sp_comanda_cambiar_estado($1::char(10), 'PRE', $2::char(10))",
      [params.id_comanda, contexto.usuario],
      contexto,
    );
  }

  /** Marca la comanda como entregada. */
  async entregar(params, datos, contexto) {
    return this.procedimiento(
      "select sp_comanda_cambiar_estado($1::char(10), 'ENT', $2::char(10))",
      [params.id_comanda, contexto.usuario],
      contexto,
    );
  }

  /** Cancela la comanda. */
  async cancelar(params, datos, contexto) {
    return this.procedimiento(
      "select sp_comanda_cambiar_estado($1::char(10), 'CAN', $2::char(10))",
      [params.id_comanda, contexto.usuario],
      contexto,
    );
  }
}

module.exports = ComandasRepository;
