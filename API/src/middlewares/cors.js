/* =========================================================================
   ESLABÓN 1 · CORS
   Solo los frontends de la lista blanca (CORS_ORIGENES en .env) pueden
   llamar a la API desde un navegador. Peticiones sin cabecera Origin
   (curl, Thunder Client, otro servidor) no son de navegador y pasan.
   Un origen no autorizado recibe 403 y la cadena se DETIENE aquí.
   ========================================================================= */
'use strict';

const cors = require('cors');
const config = require('../config');
const ErrorApi = require('../utils/ErrorApi');

const permitidos = new Set(config.cors.origenes);

const opciones = {
  origin(origen, listo) {
    if (!origen || permitidos.has(origen)) return listo(null, true);
    return listo(ErrorApi.prohibido(`El origen ${origen} no está autorizado para usar la API (CORS).`));
  },
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id'],
  exposedHeaders: ['Location', 'X-Request-Id', 'X-Total-Count', 'RateLimit-Remaining'],
  credentials: false, // el token viaja en Authorization, no en cookies
  maxAge: 600,        // el navegador recuerda el preflight 10 minutos
};

module.exports = cors(opciones);
