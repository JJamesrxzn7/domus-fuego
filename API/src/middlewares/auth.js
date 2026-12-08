/* =========================================================================
   ESLABÓN 3 · AUTORIZACIÓN (autenticación + permisos)
   auth      → exige "Authorization: Bearer <token>" válido. Si falta o es
               inválido responde 401 y la cadena se detiene.
               También revisa en la base que la cuenta siga activa y que el
               token sea posterior al último cambio de clave, y cierra la
               sesión tras SESION_INACTIVIDAD_MIN minutos sin peticiones.
   permiso() → exige que el rol del usuario tenga el permiso (módulo +
               acción) en la base (fn_usuario_tiene_permiso). Si no, 403.
   ========================================================================= */
'use strict';

const AuthRepository = require('../repositories/auth.repository');
const tokens = require('../utils/tokens');
const ErrorApi = require('../utils/ErrorApi');

/**
 * @param {object} [opciones]
 * @param {boolean} [opciones.permitirCambioPendiente] deja pasar aunque el
 *        usuario deba cambiar su clave (solo para /auth/perfil y /auth/cambiar-clave).
 */
function auth(opciones = {}) {
  return async function autenticar(req, res, next) {
    const cabecera = req.get('Authorization') || '';
    const [tipo, token] = cabecera.split(' ');
    if (tipo !== 'Bearer' || !token) {
      return next(ErrorApi.noAutenticado('Falta el token. Envía la cabecera Authorization: Bearer <token>.'));
    }

    let carga;
    try {
      carga = tokens.verificar(token);
    } catch (e) {
      const vencido = e.name === 'TokenExpiredError';
      return next(ErrorApi.noAutenticado(vencido ? 'Tu sesión expiró. Vuelve a ingresar.' : 'El token no es válido.'));
    }
    if (tokens.estaRevocado(carga)) return next(ErrorApi.noAutenticado('La sesión fue cerrada. Vuelve a ingresar.'));
    if (!tokens.registrarActividad(carga)) {
      return next(ErrorApi.noAutenticado('Tu sesión se cerró por inactividad. Vuelve a ingresar.'));
    }

    const cuenta = await AuthRepository.obtener().estadoCuenta(carga.sub);
    if (!cuenta || cuenta.estado_usr.trim() !== 'ACT') {
      return next(ErrorApi.noAutenticado('Tu usuario está inactivo o bloqueado.'));
    }
    // Margen de 2 s por diferencia de reloj entre Render y Supabase. Los cambios
    // de clave hechos por la API además revocan los tokens en el acto (utils/tokens).
    if (cuenta.usr_fechacambioclave && tokens.emitido(carga) < cuenta.usr_fechacambioclave.getTime() - 2000) {
      return next(ErrorApi.noAutenticado('Tu clave cambió. Vuelve a ingresar.'));
    }

    req.usuario = { id: carga.sub, nombre: carga.nombre, roles: carga.roles, admin: carga.admin, token: carga };
    req.contexto = { usuario: carga.sub, ip: req.ip };

    if (cuenta.usr_requierecambioclave && !opciones.permitirCambioPendiente) {
      return next(new ErrorApi(403, 'Debes cambiar tu clave antes de continuar.', { codigo: 'CAMBIO_CLAVE' }));
    }
    return next();
  };
}

/**
 * Fábrica de middlewares de permiso.
 * @param {string} modulo  ej. 'VENTAS'
 * @param {string|null} accion ej. 'APROBAR'; null = basta con haber iniciado sesión
 */
function permiso(modulo, accion) {
  return async function exigirPermiso(req, res, next) {
    // Siempre se consulta la base (no el token): si a alguien le quitan un
    // rol, pierde el permiso de inmediato. ADMINISTRADOR pasa cualquier permiso.
    // Sin acción concreta (listas para los selectores): basta con tener algún
    // permiso. Una cuenta sin roles (recién registrada) no ve nombres de nadie.
    if (!accion) {
      if (req.usuario.admin || await AuthRepository.obtener().tieneAlgunPermiso(req.usuario.id)) return next();
      return next(ErrorApi.prohibido('Tu cuenta todavía no tiene un rol asignado. Pide al administrador que te asigne uno.'));
    }
    const ok = await AuthRepository.obtener().tienePermiso(req.usuario.id, modulo, accion);
    if (!ok) return next(ErrorApi.prohibido(`No tienes permiso para ${accion.toLowerCase().replace('_', ' ')} en ${modulo.toLowerCase().replace('_', ' ')}.`));
    return next();
  };
}

module.exports = { auth, permiso };
