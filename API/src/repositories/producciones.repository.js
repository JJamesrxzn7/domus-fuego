/* =========================================================================
   REPOSITORIO · Producción interna (tabla "producciones")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ProduccionesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/producciones.model');

class ProduccionesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Registra una producción de sub-receta (sp_produccion_crear). */
  async registrar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_produccion_crear($1::char(10), $2::numeric, coalesce($3::char(10), (select id_empleado from usuarios where id_usuario = $6::char(10))), $4::date, $5::varchar, $6::char(10))',
      [datos.id_insumo, datos.prd_cantidad, datos.id_empleado, datos.prd_fecha_caducidad, datos.prd_observacion, contexto.usuario],
      contexto,
    );
  }

  /** Aprueba: descuenta ingredientes y crea el lote producido. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_produccion_aprobar($1::char(10), $2::char(10))',
      [params.id_produccion, contexto.usuario],
      contexto,
    );
  }

  /** Anula la producción. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_produccion_anular($1::char(10), $2::char(10))',
      [params.id_produccion, contexto.usuario],
      contexto,
    );
  }
}

module.exports = ProduccionesRepository;
