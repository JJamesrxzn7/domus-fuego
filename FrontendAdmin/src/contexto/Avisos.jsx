/* =========================================================================
   Avisos (toasts) y anuncios para lectores de pantalla.
   useAvisos() → { aviso(texto, tono, ms), anunciar(texto) }
   tono: ok | error | info | aviso. Los errores no se cierran solos.
   ========================================================================= */
import { createContext, useCallback, useContext, useMemo, useRef, useState } from 'react';
import Icono from '../componentes/Icono.jsx';

const Contexto = createContext(null);
export const useAvisos = () => useContext(Contexto);

const ICONOS = { ok: 'circle-check', error: 'circle-alert', info: 'info', aviso: 'triangle-alert' };

export function AvisosProvider({ children }) {
  const [lista, setLista] = useState([]);
  const [anuncio, setAnuncio] = useState('');
  const siguiente = useRef(0);

  const quitar = useCallback((id) => setLista((l) => l.filter((a) => a.id !== id)), []);

  const aviso = useCallback((texto, tono = 'ok', ms) => {
    const id = ++siguiente.current;
    setLista((l) => [...l, { id, texto, tono }].slice(-4)); // como máximo 4 a la vez
    if (tono !== 'error') setTimeout(() => quitar(id), ms || 6000);
  }, [quitar]);

  const anunciar = useCallback((texto) => {
    setAnuncio('');
    setTimeout(() => setAnuncio(texto), 60); // vaciar y volver a poner: así se lee aunque se repita
  }, []);

  const valor = useMemo(() => ({ aviso, anunciar }), [aviso, anunciar]);

  return (
    <Contexto.Provider value={valor}>
      {children}
      <div className="avisos" aria-live="polite" aria-relevant="additions">
        {lista.map((a) => (
          <div key={a.id} className={`aviso aviso--${a.tono}`} role={a.tono === 'error' ? 'alert' : 'status'}>
            <Icono nombre={ICONOS[a.tono] || 'info'} />
            <p>{a.texto}</p>
            <button type="button" aria-label="Cerrar aviso" onClick={() => quitar(a.id)}>
              <Icono nombre="x" />
            </button>
          </div>
        ))}
      </div>
      <div className="sr-only" aria-live="polite">{anuncio}</div>
    </Contexto.Provider>
  );
}
