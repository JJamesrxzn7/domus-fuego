/* =========================================================================
   LÍMITE DE INTENTOS DE INGRESO POR IP
   Complementa el bloqueo por usuario de la base (5 intentos): evita que
   una misma IP pruebe muchas cuentas distintas. Responde 429 al pasarse.
   En memoria: suficiente para una sola instancia en Render.
   ========================================================================= */
'use strict';

const config = require('../config');
const ErrorApi = require('../utils/ErrorApi');

const intentos = new Map(); // ip → { cuenta, reinicio }

function limiteLogin(req, res, next) {
  const { ventanaMs, maximo } = config.limiteLogin;
  const ahora = Date.now();
  let registro = intentos.get(req.ip);
  if (!registro || registro.reinicio < ahora) {
    registro = { cuenta: 0, reinicio: ahora + ventanaMs };
    intentos.set(req.ip, registro);
  }
  registro.cuenta += 1;
  res.set('RateLimit-Remaining', String(Math.max(0, maximo - registro.cuenta)));
  if (registro.cuenta > maximo) {
    const segundos = Math.ceil((registro.reinicio - ahora) / 1000);
    res.set('Retry-After', String(segundos));
    return next(new ErrorApi(429, `Demasiados intentos de ingreso. Espera ${Math.ceil(segundos / 60)} minuto(s).`, { codigo: 'LIMITE' }));
  }
  return next();
}

setInterval(() => {
  const ahora = Date.now();
  for (const [ip, r] of intentos) if (r.reinicio < ahora) intentos.delete(ip);
}, 5 * 60 * 1000).unref();

module.exports = limiteLogin;
