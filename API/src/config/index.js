/* =========================================================================
   CONFIGURACIÓN GENERAL
   Lee las variables de entorno (.env en local, "Environment" en Render) una
   sola vez y exporta un objeto inmutable. Ningún otro archivo lee
   process.env directamente: así la configuración queda en un único lugar.
   ========================================================================= */
'use strict';

require('dotenv').config();

const entorno = process.env.NODE_ENV || 'development';
const produccion = entorno === 'production';

function lista(valor) {
  return String(valor || '')
    .split(',')
    .map((s) => s.trim().replace(/\/+$/, ''))
    .filter(Boolean);
}

function entero(valor, porDefecto) {
  const n = Number.parseInt(valor, 10);
  return Number.isFinite(n) ? n : porDefecto;
}

const config = {
  entorno,
  produccion,
  puerto: entero(process.env.PORT, 3000),

  // Base de datos (Supabase domus-fuego). La cadena la copias desde
  // Supabase → Connect → "Session pooler" y reemplazas la contraseña.
  db: {
    url: process.env.DATABASE_URL || '',
    // Certificado raíz de Supabase (opcional): Supabase → Settings → Database → SSL.
    certificadoCA: process.env.DB_SSL_CA || '',
    ssl: process.env.DB_SSL !== 'false',
    maxConexiones: entero(process.env.DB_POOL_MAX, 5),
  },

  // Autenticación con JWT (el login valida la clave en PostgreSQL con sp_login).
  jwt: {
    secreto: process.env.JWT_SECRET || '',
    expira: process.env.JWT_EXPIRA || '8h',
    // Minutos sin ninguna petición tras los que la sesión se cierra.
    inactividadMin: Number(process.env.SESION_INACTIVIDAD_MIN) > 0 ? Number(process.env.SESION_INACTIVIDAD_MIN) : 10,
    emisor: 'domus-fuego-api',
  },

  // Orígenes (frontends) que pueden llamar a la API desde el navegador.
  cors: {
    origenes: lista(process.env.CORS_ORIGENES),
  },

  // HTTPS: en Render el certificado lo pone Render (proxy). Si quieres HTTPS
  // también en tu PC, indica aquí la ruta del certificado y su llave.
  https: {
    forzar: process.env.FORZAR_HTTPS ? process.env.FORZAR_HTTPS === 'true' : produccion,
    certificado: process.env.HTTPS_CERT || '',
    llave: process.env.HTTPS_KEY || '',
  },

  paginacion: {
    porDefecto: 20,
    maximo: 100, // límite estricto exigido: nunca más de 100 registros por página
  },

  // Intentos de login por IP antes de frenar (además del bloqueo por usuario en la base).
  limiteLogin: { ventanaMs: 15 * 60 * 1000, maximo: 20 },
};

// Falla temprano y con un mensaje claro si falta algo imprescindible.
const faltantes = [];
if (!config.db.url) faltantes.push('DATABASE_URL');
if (!config.jwt.secreto || config.jwt.secreto.length < 32) faltantes.push('JWT_SECRET (mínimo 32 caracteres)');
if (faltantes.length) {
  throw new Error(`Faltan variables de entorno: ${faltantes.join(', ')}. Revisa el archivo .env (copia .env.example).`);
}
if (config.db.url.includes('PON_AQUI_TU_PASSWORD')) {
  throw new Error('En .env, DATABASE_URL todavía tiene el marcador PON_AQUI_TU_PASSWORD: pon la contraseña real de la base de Supabase.');
}

module.exports = Object.freeze(config);
