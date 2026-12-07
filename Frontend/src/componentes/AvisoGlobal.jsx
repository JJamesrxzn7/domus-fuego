/* =========================================================================
   Red de seguridad: cualquier error inesperado se registra en la consola y se
   avisa al cliente con un mensaje amable y un botón para recargar.
   - AvisoProvider: guarda el aviso visible y escucha errores globales.
   - LimiteDeErrores: atrapa errores al dibujar componentes (Error Boundary).
   ========================================================================= */
import { Component, createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';

const ContextoAviso = createContext(() => {});

/** Devuelve la función avisar(mensaje) para mostrar el aviso global. */
export const useAviso = () => useContext(ContextoAviso);

export function AvisoProvider({ children }) {
  const [mensaje, setMensaje] = useState(null);
  const avisar = useCallback((texto) => setMensaje(texto), []);

  useEffect(() => {
    let mostrado = false;
    const inesperado = (origen, detalle) => {
      console.error(`[Domus Fuego] Error inesperado (${origen}):`, detalle);
      if (mostrado) return;
      mostrado = true;
      setMensaje('Algo no funcionó como esperábamos. Si la página no responde, recárgala.');
    };
    const alError = (e) => {
      // Solo errores de nuestro propio código (no de extensiones del navegador).
      if (e.filename && e.filename.startsWith(location.origin)) inesperado('script', e.error || e.message);
    };
    const alRechazo = (e) => {
      if (e.reason && e.reason.name === 'AbortError') return;
      inesperado('promesa', e.reason);
    };
    window.addEventListener('error', alError);
    window.addEventListener('unhandledrejection', alRechazo);
    return () => {
      window.removeEventListener('error', alError);
      window.removeEventListener('unhandledrejection', alRechazo);
    };
  }, []);

  const valor = useMemo(() => avisar, [avisar]);
  return (
    <ContextoAviso.Provider value={valor}>
      {children}
      <div className="aviso-global" role="alert" hidden={!mensaje}>
        {mensaje && (
          <>
            <p>{mensaje}</p>
            <button type="button" className="enlace boton-texto" onClick={() => window.location.reload()}>
              Recargar la página
            </button>
          </>
        )}
      </div>
    </ContextoAviso.Provider>
  );
}

/** Si un componente falla al dibujarse, se muestra un mensaje en lugar de una página en blanco. */
export class LimiteDeErrores extends Component {
  state = { error: null };

  static getDerivedStateFromError(error) {
    return { error };
  }

  componentDidCatch(error, info) {
    console.error('[Domus Fuego] Error al mostrar la página', error, info.componentStack);
  }

  render() {
    if (!this.state.error) return this.props.children;
    return (
      <section className="seccion pagina-corta">
        <div className="contenedor centrado">
          <h1 tabIndex={-1}>Algo no funcionó como esperábamos</h1>
          <p>Recarga la página. Si el problema continúa, visítanos o vuelve a intentarlo más tarde.</p>
          <div className="grupo-botones grupo-botones--centrado">
            <button type="button" className="boton boton--primario" onClick={() => window.location.reload()}>
              Recargar la página
            </button>
          </div>
        </div>
      </section>
    );
  }
}
