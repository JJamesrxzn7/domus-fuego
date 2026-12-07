import { Link } from 'react-router';
import CONFIG from '../nucleo/config.js';
import Horario from './Horario.jsx';
import Icono, { recurso } from './Icono.jsx';

export default function Pie() {
  const { telefono, mapa } = CONFIG.restaurante;
  return (
    <footer className="pie">
      <div className="contenedor pie__rejilla">
        <div>
          <img src={recurso("img/marca/logo-blanco.png")} alt="Domus Fuego" width="150" height="76" loading="lazy" />
          <p className="pie__lema">Pasión argentina, raíces ecuatorianas y la mejor cocina al fuego.</p>
        </div>
        <div>
          <h2 className="pie__titulo">Visítanos</h2>
          <p className="icono-texto">
            <Icono nombre="map-pin" />
            <span>García Moreno E2-55<br />Quito 170901, Ecuador</span>
          </p>
          <a className="enlace" href={mapa} target="_blank" rel="noopener noreferrer">
            Cómo llegar <span className="sr-only">(abre Google Maps en otra pestaña)</span>
          </a>
          {telefono && (
            <p className="icono-texto">
              <Icono nombre="phone" />
              <a className="enlace" href={`tel:${telefono}`}>{telefono}</a>
            </p>
          )}
        </div>
        <div>
          <h2 className="pie__titulo">Horario</h2>
          <Horario />
        </div>
        <div>
          <h2 className="pie__titulo">Síguenos</h2>
          <ul className="lista-simple">
            <li>
              <a className="icono-texto enlace" href="https://www.instagram.com/domusfuego/" target="_blank" rel="noopener noreferrer">
                <Icono nombre="instagram" /> @domusfuego
                <span className="sr-only">en Instagram (abre en otra pestaña)</span>
              </a>
            </li>
            <li>
              <a className="icono-texto enlace" href="https://www.facebook.com/search/top?q=Domus%20Fuego" target="_blank" rel="noopener noreferrer">
                <Icono nombre="facebook" /> Domus Fuego
                <span className="sr-only">en Facebook (abre en otra pestaña)</span>
              </a>
            </li>
          </ul>
          <Link to="/reservas" className="boton boton--dorado">Reservar mesa</Link>
        </div>
      </div>
      <div className="contenedor pie__legal">
        <p>© {new Date().getFullYear()} Domus Fuego · Quito, Ecuador</p>
        {CONFIG.urlErp && (
          <a className="boton boton--contorno boton--compacto" href={CONFIG.urlErp}>
            <Icono nombre="log-in" /> Acceso del personal
          </a>
        )}
      </div>
    </footer>
  );
}
