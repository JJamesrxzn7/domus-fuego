/* =========================================================================
   REPOSITORIO · Roles de pago (tabla "pagos")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa PagosRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/pagos.model');
const ErrorApi = require('../utils/ErrorApi');

class PagosRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Crea un rol de pagos para un período (sp_pago_crear). */
  async registrar(params, datos, contexto) {
    if (datos.pag_fecha_fin < datos.pag_fecha_inicio) throw ErrorApi.solicitud('La fecha fin no puede ser anterior a la fecha de inicio.', { codigo: 'VALIDACION', campo: 'pag_fecha_fin' });
    return this.procedimiento(
      'select sp_pago_crear($1::varchar, $2::date, $3::date, $4::char(10))',
      [datos.pag_descripcion, datos.pag_fecha_inicio, datos.pag_fecha_fin, contexto.usuario],
      contexto,
    );
  }

  /** Calcula la nómina de todos los empleados activos (sp_pago_generar_nomina). */
  async generarNomina(params, datos, contexto) {
    return this.procedimiento(
      'select sp_pago_generar_nomina($1::char(10), $2::char(10))',
      [params.id_pago, contexto.usuario],
      contexto,
    );
  }

  /** Agrega una bonificación a un empleado (sp_pago_agregar_bonificacion). */
  async agregarBonificacion(params, datos, contexto) {
    return this.procedimiento(
      'select sp_pago_agregar_bonificacion($1::char(10), $2::char(10), $3::char(10), $4::numeric, coalesce($5::date, fn_hoy()), $6::char(10))',
      [params.id_pago, datos.id_empleado, datos.id_bonificacion, datos.bxe_valor, datos.bxe_fecha, contexto.usuario],
      contexto,
    );
  }

  /** Agrega un descuento a un empleado (sp_pago_agregar_descuento). */
  async agregarDescuento(params, datos, contexto) {
    return this.procedimiento(
      'select sp_pago_agregar_descuento($1::char(10), $2::char(10), $3::char(10), $4::numeric, coalesce($5::date, fn_hoy()), $6::char(10))',
      [params.id_pago, datos.id_empleado, datos.id_descuento, datos.dxe_valor, datos.dxe_fecha, contexto.usuario],
      contexto,
    );
  }

  /** Aprueba el rol de pagos. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_pago_aprobar($1::char(10), $2::char(10))',
      [params.id_pago, contexto.usuario],
      contexto,
    );
  }

  /** Anula el rol de pagos. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_pago_anular($1::char(10), $2::char(10))',
      [params.id_pago, contexto.usuario],
      contexto,
    );
  }
}

module.exports = PagosRepository;
