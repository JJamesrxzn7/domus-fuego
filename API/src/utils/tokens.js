/* =========================================================================
   TOKENS JWT
   - Se firman con HS256 y JWT_SECRET (solo lo conoce el servidor).
   - Llevan un identificador único (jti) para poder revocarlos al salir.
   - Revocaciones en memoria: al cerrar sesión o al "cerrar sesiones" de un
     usuario. Si el servidor se reinicia se pierden, pero los tokens igual
     vencen (JWT_EXPIRA) y además cualquier cambio de clave invalida los
     tokens anteriores (se compara con usr_fechacambioclave).
   ========================================================================= */
'use strict';

const jwt = require('jsonwebtoken');
const { randomUUID } = require('node:crypto');
const config = require('../config');

const revocados = new Map();      // jti → vencimiento (ms)
const revocadosDesde = new Map(); // id_usuario → instante (s) desde el que no valen sus tokens

function firmar(perfil) {
  return jwt.sign(
    // emitido: instante exacto en milisegundos (iat solo guarda segundos) para
    // comparar con el último cambio de clave sin ambigüedad.
    { nombre: perfil.nombre, roles: perfil.roles || [], admin: Boolean(perfil.es_admin), emitido: Date.now() },
    config.jwt.secreto,
    { algorithm: 'HS256', subject: perfil.id_usuario.trim(), expiresIn: config.jwt.expira, issuer: config.jwt.emisor, jwtid: randomUUID() },
  );
}

function verificar(token) {
  return jwt.verify(token, config.jwt.secreto, { algorithms: ['HS256'], issuer: config.jwt.emisor });
}

function revocar(carga) {
  revocados.set(carga.jti, carga.exp * 1000);
}

function revocarUsuario(idUsuario) {
  revocadosDesde.set(String(idUsuario).trim(), Date.now());
}

function estaRevocado(carga) {
  if (revocados.has(carga.jti)) return true;
  const desde = revocadosDesde.get(carga.sub);
  return desde !== undefined && emitido(carga) <= desde;
}

/** Milisegundos en que se emitió el token. */
function emitido(carga) {
  return Number.isFinite(carga.emitido) ? carga.emitido : carga.iat * 1000;
}

// Limpieza periódica de revocaciones ya vencidas (no retiene el proceso).
setInterval(() => {
  const ahora = Date.now();
  for (const [jti, vence] of revocados) if (vence < ahora) revocados.delete(jti);
}, 10 * 60 * 1000).unref();

module.exports = { firmar, verificar, revocar, revocarUsuario, estaRevocado, emitido };
