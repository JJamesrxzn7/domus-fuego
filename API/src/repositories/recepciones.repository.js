/* =========================================================================
   REPOSITORIO · Recepciones (tabla "recepciones")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa RecepcionesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/recepciones.model');

class RecepcionesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Registra lo recibido de un insumo (sp_recepcion_registrar_linea). */
  async registrarLinea(params, datos, contexto) {
    return this.procedimiento(
      'select sp_recepcion_registrar_linea($1::char(10), $2::char(10), $3::numeric, $4::varchar, $5::date, $6::varchar, $7::char(10))',
      [params.id_recibo, datos.id_insumo, datos.ixr_qty_recibida, datos.ixr_lote_proveedor, datos.ixr_fecha_caducidad, datos.ixr_motivo, contexto.usuario],
      contexto,
    );
  }

  /** Confirma la recepción: los insumos entran a bodega como lotes. */
  async recibir(params, datos, contexto) {
    return this.procedimiento(
      'select sp_recepcion_recibir($1::char(10), $2::char(10))',
      [params.id_recibo, contexto.usuario],
      contexto,
    );
  }

  /** Cancela la recepción. */
  async cancelar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_recepcion_cancelar($1::char(10), $2::char(10))',
      [params.id_recibo, contexto.usuario],
      contexto,
    );
  }
}

module.exports = RecepcionesRepository;
