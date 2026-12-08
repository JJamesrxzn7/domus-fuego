import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

/* Política de seguridad de contenido (CSP), solo en la compilación publicada:
   scripts y estilos solo del propio sitio, conexiones solo a Supabase por HTTPS
   (la carta y las reservas), sin <object> y sin <base> ajena. */
function csp() {
  const supabase = new URL(process.env.VITE_SUPABASE_URL || 'https://cryatladsjnhjpgehnys.supabase.co').origin;
  const politica = [
    "default-src 'self'",
    "script-src 'self'",
    "style-src 'self'",
    "img-src 'self' data: https:",
    "font-src 'self'",
    `connect-src 'self' ${supabase}`,
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    'upgrade-insecure-requests',
  ].join('; ');
  return {
    name: 'csp',
    apply: 'build',
    transformIndexHtml: (html) => html.replace('<meta charset="UTF-8">', `<meta charset="UTF-8">
  <meta http-equiv="Content-Security-Policy" content="${politica}">
  <meta name="referrer" content="strict-origin-when-cross-origin">`),
  };
}

/* Vite: servidor de desarrollo con recarga instantánea y compilación a archivos
   estáticos (carpeta dist/) que se suben a cualquier hosting. */
export default defineConfig({
  /* Carpeta donde se publica. En tu PC es "/"; el flujo de GitHub Pages la fija
     con VITE_BASE=/<repositorio>/ porque allí el sitio vive en una subcarpeta. */
  base: process.env.VITE_BASE || '/',
  plugins: [react(), csp()],
  server: { host: '127.0.0.1' },
  preview: { host: '127.0.0.1' },
  build: { target: 'es2022' },
});
