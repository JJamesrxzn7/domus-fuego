/* =========================================================================
   REPOSITORIO · Reservas (tabla "reservas")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa ReservasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/reservas.model');

class ReservasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Registra una reserva recibida por teléfono o en el local (sp_reserva_crear, valida teléfono y fecha). */
  async registrar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_reserva_crear($1::varchar, $2::varchar, $3::date, $4::time, $5::int, $6::varchar, $7::varchar, $8::varchar, $9::char(3), $10::char(10))',
      [datos.res_nombre_contacto, datos.res_telefono, datos.res_fecha, datos.res_hora, datos.res_num_personas, datos.res_mail, datos.res_ocasion, datos.res_observaciones, datos.res_origen, datos.id_cliente],
      contexto,
    );
  }

  /** Confirma la reserva (queda a nombre del empleado del usuario). */
  async confirmar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_reserva_confirmar($1::char(10), (select id_empleado from usuarios where id_usuario = $2::char(10)), $2::char(10))',
      [params.id_reserva, contexto.usuario],
      contexto,
    );
  }

  /** Cancela la reserva con un motivo. */
  async cancelar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_reserva_cancelar($1::char(10), $2::varchar, $3::char(10))',
      [params.id_reserva, datos.motivo, contexto.usuario],
      contexto,
    );
  }

  /** Registra que el cliente asistió. */
  async asistio(params, datos, contexto) {
    return this.procedimiento(
      'select sp_reserva_registrar_asistencia($1::char(10), true, $2::char(10))',
      [params.id_reserva, contexto.usuario],
      contexto,
    );
  }

  /** Registra que el cliente no asistió. */
  async noAsistio(params, datos, contexto) {
    return this.procedimiento(
      'select sp_reserva_registrar_asistencia($1::char(10), false, $2::char(10))',
      [params.id_reserva, contexto.usuario],
      contexto,
    );
  }
}

module.exports = ReservasRepository;
