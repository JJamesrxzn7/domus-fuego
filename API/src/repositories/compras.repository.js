/* =========================================================================
   REPOSITORIO · Órdenes de compra (tabla "compras")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ComprasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/compras.model');
const ErrorApi = require('../utils/ErrorApi');

class ComprasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Crea una orden de compra abierta (sp_compra_crear). */
  async registrar(params, datos, contexto) {
    const hoy = new Date().toLocaleDateString('en-CA', { timeZone: 'America/Guayaquil' });
    if (datos.oc_fechaentrega && datos.oc_fechaentrega < hoy) {
      throw ErrorApi.solicitud('La entrega esperada no puede ser antes de hoy.', { codigo: 'VALIDACION', campo: 'oc_fechaentrega' });
    }
    return this.procedimiento(
      'select sp_compra_crear($1::char(10), $2::timestamptz, $3::char(10))',
      [datos.id_proveedor, datos.oc_fechaentrega, contexto.usuario],
      contexto,
    );
  }

  /** Agrega un insumo a la orden (sp_compra_agregar_insumo). */
  async agregarInsumo(params, datos, contexto) {
    return this.procedimiento(
      'select sp_compra_agregar_insumo($1::char(10), $2::char(10), $3::numeric, $4::numeric, $5::char(10), $6::char(10))',
      [params.id_compra, datos.id_insumo, datos.ixo_cantidad, datos.ixo_valor, datos.id_um_compra, contexto.usuario],
      contexto,
    );
  }

  /** Quita un insumo de la orden abierta (sp_compra_quitar_insumo). */
  async quitarInsumo(params, datos, contexto) {
    return this.procedimiento(
      'select sp_compra_quitar_insumo($1::char(10), $2::char(10), $3::char(10))',
      [params.id_compra, params.id_insumo, contexto.usuario],
      contexto,
    );
  }

  /** Aprueba: genera la recepción para bodega y el asiento contable. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_compra_aprobar($1::char(10), $2::char(10))',
      [params.id_compra, contexto.usuario],
      contexto,
    );
  }

  /** Anula la orden de compra. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_compra_anular($1::char(10), $2::char(10))',
      [params.id_compra, contexto.usuario],
      contexto,
    );
  }
}

module.exports = ComprasRepository;
