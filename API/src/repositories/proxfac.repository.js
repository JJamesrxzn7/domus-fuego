/* =========================================================================
   REPOSITORIO · Detalle de facturas (tabla "proxfac")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProxfacRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/proxfac.model');

class ProxfacRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Quitar una línea pasa por su procedimiento: valida el documento abierto y recalcula totales. */
  async eliminar(params, contexto) {
    await this.procedimiento(
      'select sp_factura_quitar_linea($1::char(10), $2::smallint, $3::char(10))',
      [params.id_factura, params.pxf_linea, contexto.usuario],
      contexto,
    );
    return { modo: 'fisico' };
  }
}

module.exports = ProxfacRepository;
