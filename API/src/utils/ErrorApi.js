/* Error con código HTTP y, si aplica, el campo afectado. Lo lanzan
   middlewares, repositorios y controladores; lo responde el manejador de errores. */
'use strict';

class ErrorApi extends Error {
  /**
   * @param {number} estado Código HTTP (400, 401, 403, 404, 409…)
   * @param {string} mensaje Texto claro para la persona usuaria
   * @param {object} [extra] { campo, codigo, errores }
   */
  constructor(estado, mensaje, extra = {}) {
    super(mensaje);
    this.name = 'ErrorApi';
    this.estado = estado;
    this.campo = extra.campo || null;
    this.codigo = extra.codigo || null;
    this.errores = extra.errores || null;
  }

  static solicitud(mensaje, extra) { return new ErrorApi(400, mensaje, extra); }
  static noAutenticado(mensaje = 'Inicia sesión para continuar.', extra) { return new ErrorApi(401, mensaje, { codigo: 'SESION', ...extra }); }
  static prohibido(mensaje = 'No tienes permiso para esta acción.') { return new ErrorApi(403, mensaje, { codigo: 'PERMISO' }); }
  static noEncontrado(mensaje = 'El registro no existe.') { return new ErrorApi(404, mensaje); }
  static noPermitido(mensaje) { return new ErrorApi(405, mensaje, { codigo: 'METODO' }); }
  static conflicto(mensaje, extra) { return new ErrorApi(409, mensaje, extra); }
}

module.exports = ErrorApi;
