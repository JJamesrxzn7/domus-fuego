/* =========================================================================
   REPOSITORIO · Detalle de compras (tabla "insxoc")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa InsxocRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/insxoc.model');

class InsxocRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Quitar una línea pasa por su procedimiento: valida el documento abierto y recalcula totales. */
  async eliminar(params, contexto) {
    await this.procedimiento(
      'select sp_compra_quitar_insumo($1::char(10), $2::char(10), $3::char(10))',
      [params.id_compra, params.id_insumo, contexto.usuario],
      contexto,
    );
    return { modo: 'fisico' };
  }
}

module.exports = InsxocRepository;
