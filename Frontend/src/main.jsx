/* =========================================================================
   DOMUS FUEGO · Punto de entrada de la web pública (React)
   Rutas:  /  ·  /carta  ·  /reservas  ·  cualquier otra → página 404.
   Las direcciones antiguas (index.html, carta.html…) redirigen a las nuevas
   para no romper enlaces ya compartidos.
   ========================================================================= */
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { createBrowserRouter, Navigate, RouterProvider } from 'react-router';
import { AvisoProvider } from './componentes/AvisoGlobal.jsx';
import Plantilla from './componentes/Plantilla.jsx';
import Carta from './paginas/Carta.jsx';
import Inicio from './paginas/Inicio.jsx';
import NoEncontrada from './paginas/NoEncontrada.jsx';
import Reservas from './paginas/Reservas.jsx';
import './estilos/estilos.css';

const enrutador = createBrowserRouter([
  {
    element: <Plantilla />,
    children: [
      { path: '/', element: <Inicio /> },
      { path: '/carta', element: <Carta /> },
      { path: '/reservas', element: <Reservas /> },
      { path: '/index.html', element: <Navigate to="/" replace /> },
      { path: '/carta.html', element: <Navigate to="/carta" replace /> },
      { path: '/reservas.html', element: <Navigate to="/reservas" replace /> },
      { path: '*', element: <NoEncontrada /> },
    ],
  },
], {
  /* Si el sitio vive en una subcarpeta (GitHub Pages), las rutas parten de ahí. */
  basename: import.meta.env.BASE_URL.replace(/\/$/, '') || '/',
});

createRoot(document.getElementById('raiz')).render(
  <StrictMode>
    <AvisoProvider>
      <RouterProvider router={enrutador} />
    </AvisoProvider>
  </StrictMode>
);
