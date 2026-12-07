/* =========================================================================
   ESLABÓN 2 · LOGS
   Registra cada petición: fecha, método, ruta, código de respuesta, tiempo,
   usuario e IP. Nunca escribe el cuerpo (puede traer claves) ni el token.
   Asigna un identificador (X-Request-Id) para rastrear errores.
   ========================================================================= */
'use strict';

const { randomUUID } = require('node:crypto');

function logs(req, res, next) {
  const inicio = process.hrtime.bigint();
  const entrante = req.get('X-Request-Id');
  req.id = entrante && /^[\w-]{8,64}$/.test(entrante) ? entrante : randomUUID();
  res.set('X-Request-Id', req.id);

  res.on('finish', () => {
    const ms = Number(process.hrtime.bigint() - inicio) / 1e6;
    const ruta = req.originalUrl.split('?')[0];
    const usuario = req.usuario ? req.usuario.id : '-';
    console.log(
      `[${new Date().toISOString()}] ${req.method} ${ruta} → ${res.statusCode} ${ms.toFixed(1)} ms · usuario ${usuario} · ip ${req.ip} · ${req.id}`,
    );
  });
  next();
}

module.exports = logs;
