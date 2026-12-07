/* =========================================================================
   Plantilla común de todas las páginas: enlace "Saltar al contenido",
   encabezado, contenido de la ruta (<Outlet />) y pie.
   Al navegar entre páginas (sin recargar) se sube al inicio y el foco pasa
   al título, igual que al abrir una página nueva: así lo anuncian los
   lectores de pantalla.
   ========================================================================= */
import { useEffect, useRef } from 'react';
import { Outlet, useLocation } from 'react-router';
import { LimiteDeErrores } from './AvisoGlobal.jsx';
import Encabezado from './Encabezado.jsx';
import Pie from './Pie.jsx';

export default function Plantilla() {
  const { pathname, hash } = useLocation();
  const primeraVez = useRef(true);

  useEffect(() => {
    if (primeraVez.current) {
      primeraVez.current = false;
      return;
    }
    if (hash) return; // enlaces a una sección (#cat-…) los maneja el navegador
    window.scrollTo(0, 0);
    document.querySelector('#contenido h1')?.focus({ preventScroll: true });
  }, [pathname, hash]);

  return (
    <>
      <a className="saltar" href="#contenido">Saltar al contenido principal</a>
      <Encabezado />
      <main id="contenido" tabIndex={-1}>
        <LimiteDeErrores key={pathname}>
          <Outlet />
        </LimiteDeErrores>
      </main>
      <Pie />
    </>
  );
}
