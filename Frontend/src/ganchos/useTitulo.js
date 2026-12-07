import { useEffect } from 'react';

/** Cambia el título de la pestaña (y la descripción para buscadores) mientras la página está visible. */
export default function useTitulo(titulo, descripcion) {
  useEffect(() => {
    document.title = titulo;
    if (descripcion) document.querySelector('meta[name="description"]')?.setAttribute('content', descripcion);
  }, [titulo, descripcion]);
}
