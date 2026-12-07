/* =========================================================================
   usePagina: lo que hacía render() de app.js en cada navegación.
   - Título de la pestaña ("… · Domus Fuego ERP") y migas de pan.
   - Cuando la página está lista: sube al inicio, pone el foco en el
     <h1 id="titulo-vista"> (para teclado y lectores de pantalla) y anuncia
     el título. En la primera carga no se mueve el foco.
   ========================================================================= */
import { useEffect } from 'react';
import { useLocation } from 'react-router';
import { useApp } from '../contexto/Sesion.jsx';

export default function usePagina({ titulo, migas, listo = true }) {
  const app = useApp();
  const { key } = useLocation();
  const clave = JSON.stringify(migas || []);

  useEffect(() => {
    if (!titulo) return;
    document.title = `${titulo} · Domus Fuego ERP`;
    app.migas(JSON.parse(clave));
  }, [titulo, clave]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    if (!listo || !titulo || app.foco.current.clave === key) return;
    const primera = app.foco.current.clave === null;
    app.foco.current.clave = key;
    window.scrollTo(0, 0);
    if (!primera) document.getElementById('titulo-vista')?.focus({ preventScroll: true });
    app.anunciar(titulo);
  }, [listo, key, titulo]); // eslint-disable-line react-hooks/exhaustive-deps
}
