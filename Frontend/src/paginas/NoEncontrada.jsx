import { Link } from 'react-router';
import useTitulo from '../ganchos/useTitulo.js';

export default function NoEncontrada() {
  useTitulo('Página no encontrada · Domus Fuego');
  return (
    <section className="seccion pagina-corta">
      <div className="contenedor centrado">
        <h1 tabIndex={-1}>No encontramos esta página</h1>
        <p>Puede que el enlace esté mal escrito o que la página ya no exista.</p>
        <div className="grupo-botones grupo-botones--centrado">
          <Link to="/" className="boton boton--primario">Ir al inicio</Link>
          <Link to="/carta" className="boton boton--contorno">Ver la carta</Link>
        </div>
      </div>
    </section>
  );
}
