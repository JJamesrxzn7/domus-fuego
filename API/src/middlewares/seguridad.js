/* =========================================================================
   ESLABÓN 0 · HTTPS Y CABECERAS DE SEGURIDAD
   - En Render el HTTPS lo termina su proxy: la app recibe HTTP y la cabecera
     X-Forwarded-Proto dice si el cliente usó https. Con `trust proxy`
     Express calcula req.secure correctamente.
   - forzarHttps: si alguien entra por http://, se le redirige (308, que
     conserva el método y el cuerpo) a https://. /api/salud queda libre para
     los chequeos internos de Render.
   - helmet: HSTS (el navegador recuerda usar solo HTTPS), sin MIME sniffing,
     sin iframes, CSP cerrada (la API solo devuelve JSON).
   ========================================================================= */
'use strict';

const helmet = require('helmet');
const config = require('../config');

function forzarHttps(req, res, next) {
  if (!config.https.forzar || req.secure || req.path === '/api/salud') return next();
  const destino = `https://${req.get('host')}${req.originalUrl}`;
  return res.redirect(308, destino);
}

const cabeceras = helmet({
  contentSecurityPolicy: { useDefaults: false, directives: { defaultSrc: ["'none'"], frameAncestors: ["'none'"] } },
  crossOriginResourcePolicy: { policy: 'cross-origin' },
  // HSTS solo cuando de verdad se sirve por HTTPS (en local por http no tiene sentido).
  strictTransportSecurity: config.https.forzar ? { maxAge: 31_536_000, includeSubDomains: true } : false,
  referrerPolicy: { policy: 'no-referrer' },
});

/** Las respuestas de la API tienen datos privados: que nadie las guarde en caché. */
function sinCache(req, res, next) {
  res.set('Cache-Control', 'no-store');
  next();
}

module.exports = { forzarHttps, cabeceras, sinCache };
