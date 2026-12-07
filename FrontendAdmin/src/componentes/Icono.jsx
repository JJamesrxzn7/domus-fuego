/** Ruta a un archivo de public/ que funciona en cualquier carpeta del hosting (base './'). */
export const recurso = (ruta) => `${import.meta.env.BASE_URL}${ruta}`;

/** Ícono del sprite public/iconos.svg (Lucide). Decorativo: oculto para lectores de pantalla. */
export default function Icono({ nombre, clase }) {
  return (
    <svg className={'icono' + (clase ? ' ' + clase : '')} aria-hidden="true" focusable="false">
      <use href={recurso(`iconos.svg#i-${nombre}`)} />
    </svg>
  );
}
