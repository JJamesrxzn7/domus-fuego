/** Ruta a un archivo de public/ que funciona aunque el sitio viva en una subcarpeta
    (GitHub Pages: https://usuario.github.io/repositorio/). */
export const recurso = (ruta) => `${import.meta.env.BASE_URL}${ruta}`;

/** Ícono del sprite public/iconos.svg (Lucide). Es decorativo: oculto para lectores de pantalla. */
export default function Icono({ nombre, clase = 'icono' }) {
  return (
    <svg className={clase} aria-hidden="true" focusable="false">
      <use href={recurso(`iconos.svg#i-${nombre}`)} />
    </svg>
  );
}
