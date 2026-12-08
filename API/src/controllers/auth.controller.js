/* =========================================================================
   CONTROLADOR DE SESIÓN
   POST /api/auth/login          → 200 { token, usuario } | 401
   POST /api/auth/registro       → 201 { usuario, nombre, activada } | 400 | 409
   POST /api/auth/logout         → 200 (revoca el token)
   GET  /api/auth/perfil         → 200 { usuario, permisos }
   POST /api/auth/cambiar-clave  → 200 { token nuevo }
   ========================================================================= */
'use strict';

const AuthRepository = require('../repositories/auth.repository');
const tokens = require('../utils/tokens');
const ErrorApi = require('../utils/ErrorApi');
const { problemaClave } = require('../middlewares/hash');

const repo = AuthRepository.obtener();

function limpiarPerfil(p) {
  return {
    id_usuario: p.id_usuario.trim(),
    username: p.username,
    id_empleado: p.id_empleado ? p.id_empleado.trim() : null,
    nombre: p.nombre,
    roles: p.roles || [],
    es_admin: Boolean(p.es_admin),
    requiere_cambio_clave: Boolean(p.requiere_cambio_clave),
  };
}

const authController = {
  async login(req, res) {
    const r = await repo.login(req.body.usuario, req.body.clave, req.ip);
    if (!r || !r.ok) {
      // Siempre la MISMA respuesta (OWASP A07): si dijera "bloqueado", "inactivo"
      // o "te quedan N intentos" solo cuando el usuario existe, cualquiera podría
      // averiguar qué nombres de usuario son reales. El motivo exacto queda en la
      // bitácora de la base (sp_login) para el administrador.
      return res.status(401).json({
        ok: false,
        error: {
          codigo: 'CREDENCIALES',
          mensaje: 'Usuario o clave incorrectos. Tras 5 intentos fallidos la cuenta se bloquea: si no puedes entrar, pide al administrador que la revise.',
        },
      });
    }
    const usuario = limpiarPerfil(r);
    res.status(200).json({
      ok: true,
      mensaje: r.mensaje,
      datos: { token: tokens.firmar(r), tipo: 'Bearer', usuario, permisos: await repo.permisos(usuario.id_usuario) },
    });
  },

  /** Registro desde la pantalla de ingreso (ver AuthRepository.registrar). */
  async registro(req, res) {
    const { cedula, clave } = req.body;
    const usuario = String(req.body.usuario || '').trim().toLowerCase();
    const errores = [];
    if (!/^[a-z0-9._-]{3,50}$/.test(usuario)) errores.push({ campo: 'usuario', mensaje: 'De 3 a 50 caracteres: minúsculas, números, punto o guion.' });
    const problema = problemaClave(clave);
    if (problema) errores.push({ campo: 'clave', mensaje: problema });
    if (errores.length) throw ErrorApi.solicitud(errores[0].mensaje, { codigo: 'VALIDACION', campo: errores[0].campo, errores });
    const r = await repo.registrar({ cedula: String(cedula).trim(), usuario, clave }, req.ip);
    res.status(201).json({
      ok: true,
      mensaje: r.activada ? 'Cuenta activada.' : 'Cuenta creada.',
      datos: r,
    });
  },

  async logout(req, res) {
    tokens.revocar(req.usuario.token);
    await repo.logout(req.usuario.id, req.ip);
    res.status(200).json({ ok: true, mensaje: 'Sesión cerrada.' });
  },

  async perfil(req, res) {
    const p = await repo.perfil(req.usuario.id);
    if (!p) throw ErrorApi.noEncontrado('El usuario no existe.');
    res.status(200).json({ ok: true, datos: { usuario: limpiarPerfil(p), permisos: await repo.permisos(req.usuario.id) } });
  },

  async cambiarClave(req, res) {
    const { clave_actual: actual, clave_nueva: nueva } = req.body;
    const problema = problemaClave(nueva);
    if (problema) throw ErrorApi.solicitud(problema, { codigo: 'VALIDACION', campo: 'clave_nueva', errores: [{ campo: 'clave_nueva', mensaje: problema }] });
    if (nueva === actual) throw ErrorApi.solicitud('La clave nueva debe ser distinta de la actual.', { codigo: 'VALIDACION', campo: 'clave_nueva' });
    await repo.cambiarClave(req.usuario.id, actual, nueva, req.ip);
    // El token anterior deja de valer (cambió la clave): se entrega uno nuevo.
    tokens.revocar(req.usuario.token);
    const p = await repo.perfil(req.usuario.id);
    res.status(200).json({ ok: true, mensaje: 'Clave actualizada.', datos: { token: tokens.firmar(p), usuario: limpiarPerfil(p) } });
  },
};

module.exports = authController;
