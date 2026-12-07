/* =========================================================================
   Botón del sistema. Equivale a ui.boton() de la versión HTML:
   - tono: primario | exito | peligro (estilo) · chico · soloIcono (con aria-label)
   - a: ruta interna (#/...) → se dibuja como enlace
   - ocupado: deshabilita y muestra "Procesando…" con un ícono girando
   - alClic puede devolver una promesa: mientras dura, el botón queda ocupado
   ========================================================================= */
import { forwardRef, useState } from 'react';
import { Link } from 'react-router';
import Icono from './Icono.jsx';

const Boton = forwardRef(function Boton(
  { texto, icono, tono, chico, soloIcono, clase, a, tipo = 'button', alClic, ocupado, textoOcupado, deshabilitado, titulo, ...resto },
  ref
) {
  const [trabajando, setTrabajando] = useState(false);
  const esperando = ocupado || trabajando;
  const clases = ['boton'];
  if (tono) clases.push('boton--' + tono);
  if (chico) clases.push('boton--chico');
  if (soloIcono) clases.push('boton--icono');
  if (clase) clases.push(clase);

  const contenido = esperando ? (
    <>
      <Icono nombre="loader-circle" clase="cargando" />
      {textoOcupado || 'Procesando…'}
    </>
  ) : (
    <>
      {icono && <Icono nombre={icono} />}
      {!soloIcono && texto}
    </>
  );
  const accesible = { 'aria-label': soloIcono ? texto : resto['aria-label'], title: soloIcono ? texto : titulo };

  if (a) {
    return (
      <Link ref={ref} to={a} className={clases.join(' ')} {...accesible} {...resto}>
        {contenido}
      </Link>
    );
  }

  const manejar = async (e) => {
    if (!alClic) return;
    const r = alClic(e);
    if (r && typeof r.then === 'function') {
      setTrabajando(true);
      try {
        await r;
      } finally {
        setTrabajando(false);
      }
    }
  };

  return (
    <button
      ref={ref}
      type={tipo}
      className={clases.join(' ')}
      disabled={esperando || deshabilitado}
      aria-busy={esperando || undefined}
      onClick={manejar}
      {...accesible}
      {...resto}
    >
      {contenido}
    </button>
  );
});

export default Boton;
