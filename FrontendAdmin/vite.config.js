import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

/* Política de seguridad de contenido (CSP), solo en la compilación publicada
   (en desarrollo Vite necesita scripts en línea y su websocket):
   - scripts y estilos: solo archivos del propio sitio (nada en línea ni de terceros),
     así un texto malicioso guardado en la base no puede ejecutar código;
   - conexiones: solo la API (VITE_API_URL) por HTTPS;
   - sin <object>, sin <base> ajena y los formularios solo envían al propio sitio. */
function csp() {
  const api = new URL(process.env.VITE_API_URL || 'https://domus-fuego-api.onrender.com/api').origin;
  const politica = [
    "default-src 'self'",
    "script-src 'self'",
    "style-src 'self'",
    "img-src 'self' data: https:",
    "font-src 'self'",
    `connect-src 'self' ${api}`,
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    'upgrade-insecure-requests',
  ].join('; ');
  return {
    name: 'csp',
    apply: 'build',
    transformIndexHtml: (html) => html.replace('<meta charset="utf-8">', `<meta charset="utf-8">
  <meta http-equiv="Content-Security-Policy" content="${politica}">
  <meta name="referrer" content="no-referrer">`),
  };
}

/* Vite: servidor de desarrollo y compilación a archivos estáticos (dist/).
   base './' hace que el ERP funcione en cualquier carpeta del hosting: las
   rutas internas van después del # (HashRouter), así que el servidor nunca
   necesita reglas especiales de reescritura. */
export default defineConfig({
  base: './',
  plugins: [react(), csp()],
  server: { host: '127.0.0.1' },
  preview: { host: '127.0.0.1' },
  build: {
    target: 'es2022',
    /* El paquete principal pesa ~550 KB (≈150 KB comprimido) porque incluye las
       etiquetas y el esquema de las 53 tablas. El servicio de demostración ya se
       carga aparte; se sube el umbral del aviso para que no aparezca en cada build. */
    chunkSizeWarningLimit: 600,
  },
});
