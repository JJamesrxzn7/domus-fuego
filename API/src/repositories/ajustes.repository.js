/* =========================================================================
   REPOSITORIO · Ajustes de inventario (tabla "ajustes")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa AjustesRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/ajustes.model');

class AjustesRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Crea un ajuste abierto (sp_ajuste_crear). Si no envías id_empleado se usa el del usuario. */
  async registrar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_ajuste_crear(coalesce($1::char(10), (select id_empleado from usuarios where id_usuario = $3::char(10))), $2::varchar, $3::char(10))',
      [datos.id_empleado, datos.aju_descripcion, contexto.usuario],
      contexto,
    );
  }

  /** Agrega un lote al ajuste (sp_ajuste_agregar_lote). */
  async agregarLote(params, datos, contexto) {
    return this.procedimiento(
      'select sp_ajuste_agregar_lote($1::char(10), $2::char(10), $3::numeric, $4::varchar, $5::varchar, $6::char(10))',
      [params.id_ajuste, datos.id_lote, datos.ixa_cantidad, datos.ixa_tipo_motivo, datos.ixa_observacion, contexto.usuario],
      contexto,
    );
  }

  /** Aprueba el ajuste y actualiza el inventario. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_ajuste_aprobar($1::char(10), $2::char(10))',
      [params.id_ajuste, contexto.usuario],
      contexto,
    );
  }

  /** Anula el ajuste. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_ajuste_anular($1::char(10), $2::char(10))',
      [params.id_ajuste, contexto.usuario],
      contexto,
    );
  }
}

module.exports = AjustesRepository;
