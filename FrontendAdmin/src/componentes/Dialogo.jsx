/* =========================================================================
   Diálogo modal nativo (<dialog> + showModal):
   - El navegador atrapa el foco dentro y oscurece el fondo.
   - Esc o la X llaman a alCancelar (que puede impedir el cierre, p. ej.
     para preguntar si se descartan los cambios).
   - Al cerrarse, el foco vuelve al botón que lo abrió.
   - Al abrirse, el foco va al primer campo (o al primer botón del pie).
   ========================================================================= */
import { useEffect, useId, useRef } from 'react';
import Boton from './Boton.jsx';

export default function Dialogo({ titulo, descripcion, chico, ancho, alCancelar, alEnviar, pie, sinCerrar, children, clase, enfocar }) {
  const dlg = useRef(null);
  const cuerpo = useRef(null);
  const id = useId();
  const cancelar = useRef(alCancelar);
  cancelar.current = alCancelar;

  useEffect(() => {
    const d = dlg.current;
    const origen = document.activeElement;
    d.showModal();
    const t = setTimeout(() => {
      const primero =
        enfocar?.current ||
        cuerpo.current?.querySelector('input:not([type=hidden]):not([disabled]), select:not([disabled]), textarea') ||
        d.querySelector('.dialogo__pie button');
      primero?.focus();
    }, 30);
    const alEsc = (e) => {
      e.preventDefault(); // el cierre lo decide alCancelar
      cancelar.current?.();
    };
    d.addEventListener('cancel', alEsc);
    return () => {
      clearTimeout(t);
      d.removeEventListener('cancel', alEsc);
      if (d.open) d.close();
      if (origen && origen.isConnected && typeof origen.focus === 'function') origen.focus();
    };
  }, []);

  const clases = ['dialogo'];
  if (chico) clases.push('dialogo--chico');
  if (ancho) clases.push('dialogo--ancho');
  if (clase) clases.push(clase);

  return (
    <dialog ref={dlg} className={clases.join(' ')} aria-labelledby={id + '-t'} aria-describedby={descripcion ? id + '-d' : undefined}>
      <form
        className="dialogo__forma"
        method="dialog"
        noValidate
        onSubmit={(e) => {
          e.preventDefault();
          alEnviar?.(e);
        }}
      >
        <div className="dialogo__cabeza">
          <div>
            <h2 id={id + '-t'}>{titulo}</h2>
            {descripcion && <p id={id + '-d'}>{descripcion}</p>}
          </div>
          {!sinCerrar && <Boton texto="Cerrar" icono="x" soloIcono clase="boton--texto" alClic={() => alCancelar?.()} />}
        </div>
        <div className="dialogo__cuerpo" ref={cuerpo}>{children}</div>
        {pie && <div className="dialogo__pie">{pie}</div>}
      </form>
    </dialog>
  );
}
