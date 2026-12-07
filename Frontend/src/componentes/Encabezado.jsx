/* =========================================================================
   Encabezado con menú móvil accesible:
   - El botón indica si el menú está abierto (aria-expanded) y cambia su texto.
   - Esc cierra y devuelve el foco al botón; un clic fuera también cierra.
   - En el inicio el encabezado es transparente sobre la foto de portada.
   ========================================================================= */
import { useEffect, useRef, useState } from 'react';
import { Link, NavLink, useLocation } from 'react-router';
import Icono, { recurso } from './Icono.jsx';

export default function Encabezado() {
  const [abierto, setAbierto] = useState(false);
  const [arriba, setArriba] = useState(() => window.scrollY < 24);
  const boton = useRef(null);
  const nav = useRef(null);
  const { pathname } = useLocation();
  const esInicio = pathname === '/';

  // Al cambiar de página el menú se cierra.
  useEffect(() => setAbierto(false), [pathname]);

  useEffect(() => {
    const alDesplazar = () => setArriba(window.scrollY < 24);
    window.addEventListener('scroll', alDesplazar, { passive: true });
    return () => window.removeEventListener('scroll', alDesplazar);
  }, []);

  useEffect(() => {
    if (!abierto) return undefined;
    const alTeclear = (e) => {
      if (e.key === 'Escape') {
        setAbierto(false);
        boton.current?.focus();
      }
    };
    const alClic = (e) => {
      if (!nav.current?.contains(e.target) && !boton.current?.contains(e.target)) setAbierto(false);
    };
    // Al volver a pantalla grande, el menú queda en su estado normal.
    const grande = window.matchMedia('(min-width: 761px)');
    const alCambiarTamano = (m) => m.matches && setAbierto(false);
    document.addEventListener('keydown', alTeclear);
    document.addEventListener('click', alClic);
    grande.addEventListener('change', alCambiarTamano);
    return () => {
      document.removeEventListener('keydown', alTeclear);
      document.removeEventListener('click', alClic);
      grande.removeEventListener('change', alCambiarTamano);
    };
  }, [abierto]);

  const transparente = esInicio && arriba && !abierto;

  return (
    <header className={`encabezado${transparente ? ' encabezado--transparente' : ''}`}>
      <div className="contenedor encabezado__fila">
        <Link to="/" className="encabezado__logo">
          <img src={recurso("img/marca/logo-dorado.png")} alt="Domus Fuego, ir al inicio" width="130" height="62" />
        </Link>
        <button
          type="button"
          ref={boton}
          className="encabezado__boton-menu"
          aria-expanded={abierto}
          aria-controls="navegacion-principal"
          onClick={() => setAbierto((a) => !a)}
        >
          <Icono nombre="menu" clase="icono icono-abrir" />
          <Icono nombre="x" clase="icono icono-cerrar" />
          <span className="boton-menu__texto">{abierto ? 'Cerrar' : 'Menú'}</span>
        </button>
        <nav id="navegacion-principal" ref={nav} className={`navegacion${abierto ? ' navegacion--abierta' : ''}`} aria-label="Principal">
          <ul>
            <li><NavLink to="/" end className="navegacion__enlace">Inicio</NavLink></li>
            <li><NavLink to="/carta" className="navegacion__enlace">Carta</NavLink></li>
            <li><Link to="/reservas" className="boton boton--primario boton--compacto">Reservar mesa</Link></li>
          </ul>
        </nav>
      </div>
    </header>
  );
}
