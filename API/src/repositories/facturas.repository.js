/* =========================================================================
   REPOSITORIO · Facturas (tabla "facturas")
   Hereda de BaseRepository el CRUD con el ORM (listar, obtener, crear,
   actualizar, eliminar) y la llamada segura a procedimientos almacenados.
   Singleton: usa FacturasRepository.obtener() para la instancia única.
   ========================================================================= */
'use strict';

const BaseRepository = require('./BaseRepository');
const modelo = require('../models/facturas.model');
const ErrorApi = require('../utils/ErrorApi');

class FacturasRepository extends BaseRepository {
  constructor() {
    super(modelo);
  }

  /** Abre una factura (sp_factura_crear). Sin cliente = consumidor final. */
  async registrar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_crear((select id_empleado from usuarios where id_usuario = $4::char(10)), $1::char(10), $2::varchar, $3::varchar, 0, $4::char(10))',
      [datos.id_cliente, datos.fac_formapago, datos.fac_descripcion, contexto.usuario],
      contexto,
    );
  }

  /** Agrega un producto con sus opciones (sp_factura_agregar_producto). */
  async agregarProducto(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_agregar_producto($1::char(10), $2::char(10), $3::int, $4::char(10)[], $5::varchar, $6::char(10))',
      [params.id_factura, datos.id_producto, datos.pxf_cantidad, datos.modificadores || [], datos.pxf_observacion, contexto.usuario],
      contexto,
    );
  }

  /** Quita una línea de la factura abierta (sp_factura_quitar_linea). */
  async quitarProducto(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_quitar_linea($1::char(10), $2::smallint, $3::char(10))',
      [params.id_factura, params.pxf_linea, contexto.usuario],
      contexto,
    );
  }

  /** Aplica un descuento en valor o porcentaje (sp_factura_descuento). */
  async descuento(params, datos, contexto) {
    if (datos.es_porcentaje && datos.valor > 100) throw ErrorApi.solicitud('El porcentaje no puede pasar de 100.', { codigo: 'VALIDACION', campo: 'valor' });
    return this.procedimiento(
      'select sp_factura_descuento($1::char(10), $2::numeric, $3::boolean, $4::char(10))',
      [params.id_factura, datos.valor, datos.es_porcentaje, contexto.usuario],
      contexto,
    );
  }

  /** Envía a cocina/barra lo pendiente (sp_factura_enviar). Devuelve cuántas comandas creó. */
  async enviar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_enviar($1::char(10), $2::char(10))',
      [params.id_factura, contexto.usuario],
      contexto,
    );
  }

  /** Cobra la cuenta (sp_factura_cobrar): cliente o consumidor final, forma de pago; aprueba y crea el asiento. */
  async aprobar(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_cobrar($1::char(10), $2::char(10), $3::varchar, $4::char(10))',
      [params.id_factura, datos.id_cliente || null, datos.fac_formapago || null, contexto.usuario],
      contexto,
    );
  }

  /** Anula la factura. */
  async anular(params, datos, contexto) {
    return this.procedimiento(
      'select sp_factura_anular($1::char(10), $2::char(10))',
      [params.id_factura, contexto.usuario],
      contexto,
    );
  }
}

module.exports = FacturasRepository;
