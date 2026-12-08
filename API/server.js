/* =========================================================================
   PUNTO DE ENTRADA
   - En Render: escucha en el PORT que asigna Render, por HTTP; Render pone
     el certificado y entrega la API en https://<tu-servicio>.onrender.com.
   - En tu PC: http://localhost:3000, o https://localhost:3000 si defines
     HTTPS_CERT y HTTPS_KEY en .env.
   - Al recibir SIGTERM (Render al redeplegar) cierra el servidor y el pool
     de conexiones ordenadamente.
   ========================================================================= */
'use strict';

const fs = require('node:fs');
const http = require('node:http');
const https = require('node:https');
const config = require('./src/config');
const app = require('./src/app');
const Database = require('./src/models/database');

const usarHttps = Boolean(config.https.certificado && config.https.llave);
const servidor = usarHttps
  ? https.createServer({ cert: fs.readFileSync(config.https.certificado), key: fs.readFileSync(config.https.llave) }, app)
  : http.createServer(app);

servidor.listen(config.puerto, async () => {
  const esquema = usarHttps ? 'https' : 'http';
  console.log(`API Domus Fuego escuchando en ${esquema}://localhost:${config.puerto}/api (${config.entorno})`);
  try {
    await Database.obtener().probar();
    console.log('Conexión con PostgreSQL: OK');
  } catch (e) {
    console.error('No se pudo conectar con PostgreSQL. Revisa DATABASE_URL en .env:', e.message);
  }
});

let cerrando = false;
async function apagar(senal) {
  if (cerrando) return;
  cerrando = true;
  console.log(`${senal} recibido: cerrando el servidor…`);
  servidor.close(async () => {
    await Database.obtener().cerrar();
    process.exit(0);
  });
  setTimeout(() => process.exit(1), 10_000).unref();
}
process.on('SIGTERM', () => apagar('SIGTERM'));
process.on('SIGINT', () => apagar('SIGINT'));

// Errores que escaparon a todo manejador (OWASP A10): se registran sin datos
// del usuario. Una promesa rechazada sin capturar solo se registra; una
// excepción no capturada deja el proceso en un estado desconocido, así que se
// cierra de forma ordenada y Render lo vuelve a levantar.
process.on('unhandledRejection', (motivo) => {
  console.error(`[${new Date().toISOString()}] Promesa rechazada sin manejar:`, motivo instanceof Error ? motivo.stack : motivo);
});
process.on('uncaughtException', (error) => {
  console.error(`[${new Date().toISOString()}] Excepción no capturada:`, error.stack || error);
  apagar('uncaughtException');
});
