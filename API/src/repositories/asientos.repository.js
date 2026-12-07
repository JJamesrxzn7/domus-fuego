/* =========================================================================
   REPOSITORIO · Asientos contables (tabla "asientos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa AsientosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/asientos.model');
const ErrorApi = require('../utils/ErrorApi');

class AsientosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Crea un asiento manual abierto (sp_asiento_crear). */
  async registrar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_asiento_crear($1::varchar, $2::char(10))',
      [datos.asi_descripcion, contexto.usuario],
      contexto,
    );
  }

  /** Agrega una línea al asiento (sp_asiento_agregar_linea). */
  async agregarLinea(params, datos, contexto) {
    if ((datos.cxa_debe > 0) === (datos.cxa_haber > 0)) throw ErrorApi.solicitud('Ingresa un valor en el Debe o en el Haber (solo uno).', { codigo: 'VALIDACION', campo: 'cxa_debe' });
    return this.procedimiento(
      'select sp_asiento_agregar_linea($1::char(10), $2::varchar, $3::numeric, $4::numeric, $5::char(10), $6::char(10))',
      [params.id_asiento, datos.id_cuenta, datos.cxa_debe, datos.cxa_haber, datos.id_centrocosto, contexto.usuario],
      contexto,
    );
  }

  /** Aprueba y mayoriza el asiento si cuadra; si no, queda en estado Error. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_asiento_aprobar($1::char(10), $2::char(10))',
      [params.id_asiento, contexto.usuario],
      contexto,
    );
  }

  /** Reabre un asiento pendiente o con error. */
  async reabrir(params, datos, contexto) {
    return this.procedimiento(
      'select sp_asiento_reabrir($1::char(10), $2::char(10))',
      [params.id_asiento, contexto.usuario],
      contexto,
    );
  }

  /** Anula el asiento. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_asiento_anular($1::char(10), $2::char(10))',
      [params.id_asiento, contexto.usuario],
      contexto,
    );
  }
}

module.exports = AsientosRepository;
