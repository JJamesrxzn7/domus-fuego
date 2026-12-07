/* Menú del usuario (avatar): cambiar clave, restablecer la demostración y
   cerrar sesión. Se maneja con flechas, Esc lo cierra y devuelve el foco. */
import { useEffect, useRef, useState } from 'react';
import DF, { CONFIG } from '../nucleo/index.js';
import Boton from './Boton.jsx';
import Icono from './Icono.jsx';
import { iniciales, textoRol } from '../logica/registros.js';
import { abrirCambiarClave } from '../especiales/CambiarClave.jsx';

export default function MenuUsuario({ app }) {
  const p = app.perfil;
  const [abierto, setAbierto] = useState(false);
  const boton = useRef(null);
  const menu = useRef(null);
  const caja = useRef(null);

  const cerrar = (enfocar) => {
    setAbierto(false);
    if (enfocar) boton.current?.focus();
  };

  useEffect(() => {
    if (!abierto) return undefined;
    menu.current?.querySelector('button')?.focus();
    const fuera = (e) => { if (!caja.current?.contains(e.target)) setAbierto(false); };
    document.addEventListener('click', fuera);
    return () => document.removeEventListener('click', fuera);
  }, [abierto]);

  const alTeclear = (e) => {
    const lista = [...menu.current.querySelectorAll('button')];
    const i = lista.indexOf(document.activeElement);
    if (e.key === 'Escape') { e.preventDefault(); cerrar(true); }
    if (e.key === 'ArrowDown') { e.preventDefault(); lista[(i + 1) % lista.length].focus(); }
    if (e.key === 'ArrowUp') { e.preventDefault(); lista[(i - 1 + lista.length) % lista.length].focus(); }
  };

  async function restablecer() {
    cerrar();
    const si = await app.confirmar({
      titulo: '¿Restablecer los datos de demostración?',
      texto: 'Se borrarán todos los cambios hechos en este navegador y se volverá a los datos de ejemplo. Tendrás que ingresar de nuevo.',
      aceptar: 'Restablecer', icono: 'rotate-ccw', tono: 'peligro',
    });
    if (!si) return;
    DF.api.restablecer();
    try { sessionStorage.clear(); } catch { /* sin almacenamiento */ }
    window.location.replace(window.location.pathname + '#/ingresar');
    window.location.reload();
  }

  return (
    <div className="usuario" ref={caja}>
      <button
        type="button"
        className="usuario__boton"
        ref={boton}
        aria-haspopup="true"
        aria-expanded={abierto}
        aria-controls="usuario-menu"
        title="Menú de usuario"
        onClick={() => setAbierto((a) => !a)}
      >
        <span className="avatar" aria-hidden="true">{iniciales(p.nombre)}</span>
        <span className="usuario__nombre">
          <strong>{p.nombre}</strong>
          <small>{p.roles.map(textoRol).join(', ')}</small>
        </span>
        <Icono nombre="chevron-down" />
      </button>
      <div
        className="usuario__menu"
        id="usuario-menu"
        hidden={!abierto}
        ref={menu}
        onKeyDown={alTeclear}
        onBlur={(e) => { if (e.relatedTarget && !menu.current.contains(e.relatedTarget) && e.relatedTarget !== boton.current) cerrar(); }}
      >
        <p className="campo__ayuda" style={{ padding: '0.4rem 0.75rem', margin: 0 }}>Conectado como {p.username}</p>
        <Boton texto="Cambiar mi clave" icono="key-round" clase="boton--texto" alClic={() => { cerrar(); abrirCambiarClave(app, false); }} />
        {CONFIG.modo === 'demo' && (
          <Boton texto="Restablecer datos de demostración" icono="rotate-ccw" clase="boton--texto" alClic={() => { restablecer(); }} />
        )}
        <hr />
        <Boton texto="Cerrar sesión" icono="log-out" clase="boton--texto" alClic={() => { app.salir(); }} />
      </div>
    </div>
  );
}
