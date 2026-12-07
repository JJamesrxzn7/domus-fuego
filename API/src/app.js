/* =========================================================================
   APLICACIÓN EXPRESS
   Monta la cadena de middlewares globales y las rutas. No abre el puerto:
   eso lo hace server.js (así la app se puede probar sin levantar servidor).
   ========================================================================= */
'use strict';

const express = require('express');
const config = require('./config');
const mw = require('./middlewares');
const rutas = require('./routes');

const app = express();

app.disable('x-powered-by');
// En Render hay UN proxy delante: confiar en él para conocer la IP real y si
// el cliente usó https. En local no hay proxy y no se confía en cabeceras ajenas.
app.set('trust proxy', config.produccion ? 1 : false);
app.set('json spaces', config.produccion ? 0 : 2);

// --- Eslabones globales de la cadena (en este orden) ---
app.use(mw.forzarHttps);                    // 0. http → https (en producción)
app.use(mw.cabeceras);                      // 0. cabeceras de seguridad
app.use(mw.cors);                           // 1. CORS (lista blanca)
app.use(mw.logs);                           // 2. registro de cada petición
app.use(express.json({ limit: '100kb' }));  //    cuerpo JSON

// --- Rutas de la API (auth, permisos, validación y paginación van en cada ruta) ---
app.use('/api', mw.sinCache, rutas);

// --- Final de la cadena ---
app.use(mw.rutaNoEncontrada);               // 404 en JSON
app.use(mw.manejadorErrores);               // 7. errores controlados

module.exports = app;
