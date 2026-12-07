/* =========================================================================
   DOMUS FUEGO ERP · Punto de entrada (React + Vite)
   1. Carga el servicio de datos (API real o demostración, según el modo).
   2. Monta el enrutador por hash (#/…): funciona en cualquier hosting
      estático y en cualquier carpeta, sin configurar el servidor, y
      mantiene las mismas direcciones que la versión HTML.
      #/ingresar                 ingreso
      #/crear-cuenta             registro de cuenta (solo con la API)
      #/                         tablero
      #/modulo                   resumen del módulo
      #/modulo/tabla             listado
      #/modulo/tabla/ID          ficha del registro
   ========================================================================= */
import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { createHashRouter, Outlet, RouterProvider, useRouteError } from 'react-router';
import './estilos/admin.css';
import { cargarServicio } from './nucleo/index.js';
import { AvisosProvider } from './contexto/Avisos.jsx';
import { DialogosProvider } from './contexto/Dialogos.jsx';
import Aplicacion from './paginas/Aplicacion.jsx';
import CrearCuenta from './paginas/CrearCuenta.jsx';
import Login from './paginas/Login.jsx';
import Tablero from './paginas/Tablero.jsx';
import Modulo from './paginas/Modulo.jsx';
import Lista from './paginas/Lista.jsx';
import Registro from './paginas/Registro.jsx';
import { NoEncontrada } from './paginas/Avisos.jsx';

/** Proveedores comunes a todas las rutas (avisos y diálogos). */
function Raiz() {
  return (
    <AvisosProvider>
      <DialogosProvider>
        <Outlet />
      </DialogosProvider>
    </AvisosProvider>
  );
}

/** Si una página falla al dibujarse, se muestra esto en vez de una pantalla en blanco. */
function ErrorDeRuta() {
  const error = useRouteError();
  console.error('[Domus ERP]', error);
  return (
    <main className="contenedor" style={{ padding: '2rem' }}>
      <h1>Algo salió mal</h1>
      <p>Ocurrió un error inesperado al mostrar esta página.</p>
      <p><a className="boton boton--primario" href="#/">Volver al inicio</a></p>
    </main>
  );
}

const router = createHashRouter([
  {
    element: <Raiz />,
    errorElement: <ErrorDeRuta />,
    children: [
      { path: 'ingresar', element: <Login /> },
      { path: 'crear-cuenta', element: <CrearCuenta /> },
      {
        path: '/',
        element: <Aplicacion />,
        errorElement: <ErrorDeRuta />,
        children: [
          { index: true, element: <Tablero /> },
          { path: ':modulo', element: <Modulo /> },
          { path: ':modulo/:tabla', element: <Lista /> },
          { path: ':modulo/:tabla/:id', element: <Registro /> },
          { path: '*', element: <NoEncontrada /> },
        ],
      },
    ],
  },
]);

const raiz = createRoot(document.getElementById('raiz'));
cargarServicio()
  .then(() => raiz.render(<StrictMode><RouterProvider router={router} /></StrictMode>))
  .catch((e) => {
    console.error('[Domus ERP]', e);
    document.getElementById('raiz').textContent = 'No se pudo iniciar el sistema. Recarga la página.';
  });
