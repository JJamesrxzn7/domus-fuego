/* =========================================================================
   Estructura de la aplicación (antes app.js + index.html):
   1. Verifica la sesión: sin sesión → ingreso (recordando a dónde iba);
      con clave temporal → cambio de clave obligatorio.
   2. Carga el esquema de permisos del rol y arma el contexto de sesión.
   3. Dibuja el menú lateral, la barra (migas y menú de usuario) y la
      página de la ruta actual (<Outlet />).
   Al navegar: cierra diálogos y el menú móvil. Atajo "/" para buscar.
   Inactividad: sin tocar el sistema CONFIG.inactividadMin minutos → sale.
   ========================================================================= */
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link, Outlet, useLocation, useNavigate } from 'react-router';
import DF, { CONFIG } from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Icono, { recurso } from '../componentes/Icono.jsx';
import MenuLateral from '../componentes/MenuLateral.jsx';
import MenuUsuario from '../componentes/MenuUsuario.jsx';
import { Cabecera } from '../componentes/Valores.jsx';
import { useAvisos } from '../contexto/Avisos.jsx';
import { PilaDialogos, useDialogos } from '../contexto/Dialogos.jsx';
import { SesionContexto, permisos, recordarDestino } from '../contexto/Sesion.jsx';
import { abrirCambiarClave } from '../especiales/CambiarClave.jsx';

export default function Aplicacion() {
  const { aviso, anunciar } = useAvisos();
  const { abrir, confirmar, cerrarTodos } = useDialogos();
  const navegar = useNavigate();
  const ubicacion = useLocation();
  const [sesion, setSesion] = useState({ fase: 'cargando', perfil: null, esquema: {} });
  const [migas, setMigas] = useState([]);
  const [menuAbierto, setMenuAbierto] = useState(false);
  const botonMenu = useRef(null);
  const buscarSeccion = useRef(null);
  const foco = useRef({ clave: null });
  const cambioPendiente = useRef(false);
  const appRef = useRef(null);

  const salir = useCallback(async () => {
    try { await DF.api.logout(); } catch { /* se sale igual */ }
    cerrarTodos();
    navegar('/ingresar?motivo=salida', { replace: true });
  }, [navegar, cerrarTodos]);

  /** Trata un error de la API: sesión vencida → ingreso; clave temporal → cambio; los demás, aviso. */
  const error = useCallback((err, contexto) => {
    if (err instanceof DF.ErrorApi && err.pista === 'SESION') {
      recordarDestino();
      cerrarTodos();
      navegar('/ingresar?motivo=expirada', { replace: true });
      return err.message;
    }
    if (err instanceof DF.ErrorApi && err.pista === 'CAMBIO_CLAVE') {
      appRef.current.exigirCambioClave();
      return err.message;
    }
    const msg = err instanceof DF.ErrorApi ? err.message : 'Ocurrió un error inesperado. Intenta de nuevo.';
    if (!(err instanceof DF.ErrorApi)) console.error('[Domus ERP]', contexto || '', err);
    aviso(msg, 'error');
    return msg;
  }, [aviso, navegar, cerrarTodos]);

  const app = useMemo(() => {
    const a = {
      perfil: sesion.perfil,
      esquema: sesion.esquema,
      ...permisos(sesion.esquema),
      aviso, anunciar, abrir, confirmar, error, salir,
      migas: setMigas,
      foco,
      ir: (ruta) => navegar(ruta),
      exigirCambioClave() {
        if (cambioPendiente.current) return;
        cambioPendiente.current = true;
        abrirCambiarClave(a, true);
      },
    };
    return a;
  }, [sesion, aviso, anunciar, abrir, confirmar, error, salir, navegar]);
  appRef.current = app;

  /* ---------- 1 y 2: sesión y permisos ---------- */
  useEffect(() => {
    let vivo = true;
    (async () => {
      let perfil;
      try {
        perfil = await DF.api.sesion();
      } catch (e) {
        if (!vivo) return;
        recordarDestino();
        const vencida = e.pista === 'SESION' && DF.almacen.leer('sessionStorage', 'domus-erp-sesion');
        navegar('/ingresar' + (vencida ? '?motivo=expirada' : ''), { replace: true });
        return;
      }
      if (!vivo) return;
      if (perfil.requiere_cambio_clave) {
        setSesion({ fase: 'cambio', perfil, esquema: {} });
        return;
      }
      try {
        const esquema = await DF.api.esquema();
        if (vivo) setSesion({ fase: 'lista', perfil, esquema });
      } catch (e) {
        if (!vivo) return;
        setSesion({ fase: 'error', perfil, esquema: {} });
        appRef.current.error(e, 'esquema');
      }
    })();
    return () => { vivo = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  // Clave temporal: el cambio es obligatorio antes de usar el sistema.
  useEffect(() => {
    if (sesion.fase !== 'cambio') return;
    setMigas([{ t: 'Cambio de clave' }]);
    document.title = 'Cambio de clave · Domus Fuego ERP';
    app.exigirCambioClave();
  }, [sesion.fase]); // eslint-disable-line react-hooks/exhaustive-deps

  /* ---------- Al navegar: cerrar diálogos y menú móvil ---------- */
  useEffect(() => {
    cerrarTodos();
    setMenuAbierto(false);
  }, [ubicacion.pathname, ubicacion.search, cerrarTodos]);

  /* ---------- Cierre por inactividad ---------- */
  // Cualquier clic, tecla, desplazamiento o toque cuenta como actividad y
  // mantiene viva la sesión en la API. Sin actividad en el tiempo fijado, se
  // cierra la sesión para no dejar datos a la vista en un equipo compartido.
  useEffect(() => {
    if (sesion.fase !== 'lista' && sesion.fase !== 'cambio') return undefined;
    const limite = CONFIG.inactividadMin * 60 * 1000;
    let ultimoUso = Date.now();
    let cerrando = false;
    const alUsar = () => {
      ultimoUso = Date.now();
      DF.api.mantenerSesion?.().catch((e) => appRef.current.error(e, 'mantener sesión'));
    };
    const revisar = async () => {
      if (cerrando || Date.now() - ultimoUso < limite) return;
      cerrando = true;
      recordarDestino();
      cerrarTodos();
      try { await DF.api.logout(); } catch { /* se sale igual */ }
      navegar('/ingresar?motivo=inactividad', { replace: true });
    };
    const eventos = ['pointerdown', 'keydown', 'wheel', 'touchstart'];
    eventos.forEach((ev) => document.addEventListener(ev, alUsar, { passive: true }));
    const reloj = setInterval(revisar, 15 * 1000);
    document.addEventListener('visibilitychange', revisar);
    return () => {
      eventos.forEach((ev) => document.removeEventListener(ev, alUsar));
      clearInterval(reloj);
      document.removeEventListener('visibilitychange', revisar);
    };
  }, [sesion.fase, navegar, cerrarTodos]);

  /* ---------- Atajo "/" para enfocar el buscador ---------- */
  useEffect(() => {
    const alTeclear = (e) => {
      if (e.key !== '/' || e.ctrlKey || e.metaKey || e.altKey) return;
      if (e.target.closest?.('input, textarea, select, [contenteditable], dialog')) return;
      e.preventDefault();
      (document.querySelector('.herramientas__buscar input') || buscarSeccion.current)?.focus();
    };
    document.addEventListener('keydown', alTeclear);
    return () => document.removeEventListener('keydown', alTeclear);
  }, []);

  /* ---------- Menú móvil ---------- */
  const abrirMenu = () => {
    setMenuAbierto(true);
    setTimeout(() => buscarSeccion.current?.focus(), 0);
  };
  const cerrarMenu = (enfocar) => {
    setMenuAbierto(false);
    if (enfocar) botonMenu.current?.focus();
  };

  if (sesion.fase === 'cargando') {
    return (
      <div className="cargando-app" role="status">
        <img src={recurso('img/marca/logo-dorado.png')} alt="" width="600" height="240" />
        <p>Cargando el sistema…</p>
      </div>
    );
  }

  return (
    <SesionContexto.Provider value={app}>
      <a
        className="saltar"
        href="#contenido"
        onClick={(e) => { e.preventDefault(); document.getElementById('contenido')?.focus(); }}
      >
        Saltar al contenido
      </a>
      <div className="app">
        <MenuLateral app={app} abierto={menuAbierto} alCerrar={cerrarMenu} buscarRef={buscarSeccion} />
        {menuAbierto && <div className="velo" aria-hidden="true" onClick={() => cerrarMenu(true)} />}
        <div className="principal">
          <header className="barra">
            <Boton
              ref={botonMenu}
              texto="Abrir menú"
              icono="menu"
              soloIcono
              clase="boton--texto barra__menu"
              aria-controls="lateral"
              aria-expanded={menuAbierto}
              alClic={abrirMenu}
            />
            <nav className="migas" aria-label="Ruta de navegación">
              <ol>
                <li><Link to="/">Inicio</Link></li>
                {migas.map((m, i) => {
                  const ultimo = i === migas.length - 1;
                  return (
                    <li key={i}>
                      {ultimo || !m.a ? <span aria-current={ultimo ? 'page' : undefined}>{m.t}</span> : <Link to={m.a}>{m.t}</Link>}
                    </li>
                  );
                })}
              </ol>
            </nav>
            <MenuUsuario app={app} />
          </header>
          <main id="contenido" tabIndex={-1}>
            <div className="contenedor" id="vista">
              {sesion.fase === 'lista' && <Outlet />}
              {sesion.fase === 'cambio' && (
                <Cabecera titulo="Cambio de clave obligatorio" descripcion="Antes de usar el sistema debes reemplazar tu clave temporal." />
              )}
              {sesion.fase === 'error' && (
                <div className="tarjeta">
                  <div className="vacio-estado">
                    <Icono nombre="circle-alert" />
                    <p>No se pudieron cargar los permisos de tu rol.</p>
                    <Boton texto="Reintentar" icono="refresh-cw" alClic={() => window.location.reload()} />
                  </div>
                </div>
              )}
            </div>
          </main>
        </div>
      </div>
      <PilaDialogos />
    </SesionContexto.Provider>
  );
}
