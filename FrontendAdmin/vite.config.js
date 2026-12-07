import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

/* Vite: servidor de desarrollo y compilación a archivos estáticos (dist/).
   base './' hace que el ERP funcione en cualquier carpeta del hosting: las
   rutas internas van después del # (HashRouter), así que el servidor nunca
   necesita reglas especiales de reescritura. */
export default defineConfig({
  base: './',
  plugins: [react()],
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
