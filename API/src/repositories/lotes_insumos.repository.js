/* =========================================================================
   REPOSITORIO · Lotes (tabla "lotes_insumos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa LotesInsumosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/lotes_insumos.model');

class LotesInsumosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Registra un lote de inventario inicial (sp_inventario_inicial). */
  async inventarioInicial(params, datos, contexto) {
    return this.procedimiento(
      'select sp_inventario_inicial($1::char(10), $2::numeric, $3::numeric, $4::date, $5::char(10))',
      [datos.id_insumo, datos.lot_qty_inicial, datos.lot_costo_unitario, datos.lot_fecha_caducidad, contexto.usuario],
      contexto,
    );
  }
}

module.exports = LotesInsumosRepository;
