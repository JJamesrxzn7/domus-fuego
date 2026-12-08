/* =========================================================================
   DOMUS FUEGO ERP · Configuración
   modo 'api':  conectado a la API real (carpeta API/, Node + PostgreSQL).
   modo 'demo': los datos viven en este navegador (servicio-demo.js), para
                revisar la interfaz sin servidor. Usuarios de demostración:
                admin, gerente, cajero1, cocina, bodega, contador, todos con
                la clave de demostración de abajo (solo para pruebas locales).
   Ambos valores se pueden cambiar sin tocar el código con las variables
   VITE_MODO ('api' | 'demo') y VITE_API_URL (archivo .env.local o el hosting).
   ========================================================================= */
const local = ['localhost', '127.0.0.1', '[::1]', ''].includes(location.hostname);

const CONFIG = Object.freeze({
  modo: import.meta.env.VITE_MODO === 'demo' ? 'demo' : 'api',
  nombre: 'Domus Fuego ERP',
  api: Object.freeze({
    // En tu PC: la API de `npm start`. Publicado: la URL que te dé Render.
    url: import.meta.env.VITE_API_URL || (local ? 'http://localhost:3000/api' : 'https://domus-fuego-api.onrender.com/api'),
  }),
  demo: Object.freeze({
    version: 2, // súbela al cambiar datos-demo.json: el navegador vuelve a cargarlos
    clave: 'Demo2026fuego',
    usuarios: Object.freeze([
      { usuario: 'admin', rol: 'Administrador', detalle: 'Acceso total' },
      { usuario: 'gerente', rol: 'Gerente', detalle: 'Consulta y aprobaciones' },
      { usuario: 'cajero1', rol: 'Cajero', detalle: 'Ventas y reservas' },
      { usuario: 'cocina', rol: 'Cocina', detalle: 'Comandas y producción' },
      { usuario: 'bodega', rol: 'Bodega', detalle: 'Compras e inventario' },
      { usuario: 'contador', rol: 'Contador', detalle: 'Contabilidad' },
    ]),
  }),
  porPagina: 25,
  // Minutos sin tocar el sistema tras los que se cierra la sesión.
  // Debe coincidir con SESION_INACTIVIDAD_MIN de la API.
  inactividadMin: 10,
});

export default CONFIG;
