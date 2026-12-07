/* =========================================================================
   Menú lateral por módulos (solo lo que el rol puede ver):
   - Cada módulo se abre o cierra; los abiertos se recuerdan en el navegador.
   - El módulo de la página actual se abre solo.
   - Buscador de secciones: filtra, abre los módulos que coinciden,
     Enter va a la primera sección y Esc limpia.
   - En móvil es un cajón con velo; Esc o tocar el velo lo cierran.
   ========================================================================= */
import { forwardRef, useEffect, useState } from 'react';
import { NavLink, useLocation, useNavigate } from 'react-router';
import DF, { CONFIG } from '../nucleo/index.js';
import Icono, { recurso } from './Icono.jsx';
import { rutaLista } from '../logica/registros.js';

const ABIERTOS = 'domus-erp-modulos';

const MenuLateral = forwardRef(function MenuLateral({ app, abierto, alCerrar, buscarRef }, ref) {
  const [abiertos, setAbiertos] = useState(() => new Set(DF.almacen.leer('localStorage', ABIERTOS) || []));
  const [q, setQ] = useState('');
  const { pathname } = useLocation();
  const navegar = useNavigate();

  const alternar = (id, abrir) => setAbiertos((a) => {
    const n = new Set(a);
    if (abrir) n.add(id); else n.delete(id);
    DF.almacen.guardar('localStorage', ABIERTOS, [...n]);
    return n;
  });

  // Abre el módulo de la página actual.
  useEffect(() => {
    const id = pathname.split('/')[1];
    if (id && DF.modulos.some((m) => m.id === id) && !abiertos.has(id)) alternar(id, true);
  }, [pathname]); // eslint-disable-line react-hooks/exhaustive-deps

  const consulta = DF.sinTildes(q.trim());
  const modulos = DF.modulos
    .map((m) => {
      const tablas = m.tablas.filter(app.puedeVer);
      const items = [
        { a: '/' + m.id, t: 'Resumen del módulo', buscar: DF.sinTildes(m.nombre + ' resumen'), fin: true },
        ...tablas.map((t) => ({ a: rutaLista(t), t: DF.tablas[t].t, buscar: DF.sinTildes(`${DF.tablas[t].t} ${m.nombre} ${t}`) })),
      ];
      return { ...m, tablas, items: items.filter((x) => !consulta || x.buscar.includes(consulta)) };
    })
    .filter((m) => m.tablas.length && m.items.length);
  const visibles = modulos.reduce((s, m) => s + m.items.length, 0);

  const alTeclear = (e) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      const primero = modulos.find((m) => (consulta ? true : abiertos.has(m.id)))?.items[0];
      if (primero) navegar(primero.a);
    }
    if (e.key === 'Escape' && q) {
      e.stopPropagation();
      setQ('');
    }
  };

  return (
    <aside
      ref={ref}
      className={'lateral' + (abierto ? ' lateral--abierto' : '')}
      id="lateral"
      aria-label="Navegación principal"
      onKeyDown={(e) => { if (e.key === 'Escape' && abierto) alCerrar(true); }}
    >
      <NavLink className="lateral__marca" to="/" end>
        <img src={recurso('img/marca/logo-blanco.png')} alt="Domus Fuego, ir al inicio" width="600" height="240" />
        <span>ERP</span>
      </NavLink>
      <div className="lateral__buscar" role="search">
        <label className="sr-only" htmlFor="buscar-seccion">Buscar sección</label>
        <Icono nombre="search" />
        <input
          id="buscar-seccion"
          ref={buscarRef}
          type="search"
          placeholder="Buscar sección…"
          autoComplete="off"
          maxLength={40}
          aria-controls="menu-principal"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          onKeyDown={alTeclear}
        />
      </div>
      <nav aria-label="Módulos">
        <ul id="menu-principal">
          {!consulta && (
            <li>
              <NavLink className="nav__enlace" to="/" end><Icono nombre="layout-dashboard" />Inicio</NavLink>
            </li>
          )}
          {modulos.map((m) => {
            const expandido = consulta ? true : abiertos.has(m.id);
            return (
              <li key={m.id}>
                <button
                  type="button"
                  className="nav__modulo"
                  aria-expanded={expandido}
                  aria-controls={'sub-' + m.id}
                  onClick={() => alternar(m.id, !abiertos.has(m.id))}
                >
                  <Icono nombre={m.icono} />
                  <span>{m.nombre}</span>
                  <Icono nombre="chevron-down" clase="flecha" />
                </button>
                <ul className="nav__sub" id={'sub-' + m.id} hidden={!expandido}>
                  {m.items.map((it) => (
                    <li key={it.a}>
                      <NavLink className="nav__enlace" to={it.a} end={it.fin}>{it.t}</NavLink>
                    </li>
                  ))}
                </ul>
              </li>
            );
          })}
        </ul>
        <p className="nav__vacio" role="status" hidden={!consulta || visibles > 0}>No hay secciones con ese nombre.</p>
      </nav>
      <div className="lateral__pie">
        {CONFIG.modo === 'demo' ? 'Modo demostración · datos en este navegador' : 'Conectado a la base de datos'}
      </div>
    </aside>
  );
});

export default MenuLateral;
