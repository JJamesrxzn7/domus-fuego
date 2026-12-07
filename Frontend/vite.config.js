import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

/* Vite: servidor de desarrollo con recarga instantánea y compilación a archivos
   estáticos (carpeta dist/) que se suben a cualquier hosting. */
export default defineConfig({
  /* Carpeta donde se publica. En tu PC es "/"; el flujo de GitHub Pages la fija
     con VITE_BASE=/<repositorio>/ porque allí el sitio vive en una subcarpeta. */
  base: process.env.VITE_BASE || '/',
  plugins: [react()],
  server: { host: '127.0.0.1' },
  preview: { host: '127.0.0.1' },
  build: { target: 'es2022' },
});
