/* =========================================================================
   Página de inicio. Los precios de los cortes destacados salen de la carta de
   la base de datos; si no hay conexión, quedan los del respaldo.
   ========================================================================= */
import { useMemo } from 'react';
import { Link } from 'react-router';
import Horario from '../componentes/Horario.jsx';
import Icono, { recurso } from '../componentes/Icono.jsx';
import CONFIG from '../nucleo/config.js';
import { horarioDeHoy, precio } from '../nucleo/utilidades.js';
import useCarta from '../ganchos/useCarta.js';
import useTitulo from '../ganchos/useTitulo.js';

const DESTACADOS = [
  { nombre: 'Picaña', foto: 'picana', respaldo: 18 },
  { nombre: 'Colita de cuadril', foto: 'cuadril', respaldo: 17 },
  { nombre: 'Rib eye', foto: 'ribeye', respaldo: 18 },
];

const GALERIA = [
  ['tabla', 'Tabla de degustación con cortes, chorizos, empanadas y camarones'],
  ['brindis', 'Dos copas de cóctel brindando bajo las luces del salón'],
  ['amigos', 'Amigos brindando con vino y cerveza junto a una parrillada'],
  ['old-fashioned', 'Cóctel Old Fashioned servido en la barra'],
];

export default function Inicio() {
  useTitulo(
    'Domus Fuego · Cocina a la parrilla en Quito',
    'Domus Fuego: cortes premium y cocina a la parrilla en el centro de Quito. Mira la carta y reserva tu mesa en menos de un minuto.'
  );
  const { carta } = useCarta();
  const precios = useMemo(() => {
    const mapa = new Map();
    carta.forEach((c) => c.productos.forEach((p) => mapa.set(p.nombre, p.precio)));
    return mapa;
  }, [carta]);

  return (
    <>
      <section className="portada" aria-labelledby="titulo-portada">
        <picture>
          <source media="(max-width: 699px)" srcSet={recurso("img/marca/hero-movil.webp")} />
          <img className="portada__fondo" src={recurso("img/marca/hero.webp")} alt="" fetchPriority="high" />
        </picture>
        <div className="contenedor portada__contenido">
          <h1 id="titulo-portada" tabIndex={-1}>
            <img className="portada__logo" src={recurso("img/marca/logo-dorado.png")} alt="Domus Fuego" width="420" height="200" />
            <span className="portada__lema">
              <strong>Nacido</strong> del <strong>fuego</strong>.<br /><strong>Creado</strong> para el <strong>sabor</strong>.
            </span>
          </h1>
          <p className="portada__texto">Cortes premium y cocina a la parrilla en el centro de Quito. Reserva tu mesa en menos de un minuto.</p>
          <div className="grupo-botones">
            <Link to="/reservas" className="boton boton--primario boton--grande">
              <Icono nombre="calendar-check" /> Reservar mesa
            </Link>
            <Link to="/carta" className="boton boton--contorno boton--grande">
              <Icono nombre="utensils-crossed" /> Ver la carta
            </Link>
          </div>
          <ul className="portada__datos">
            <li className="icono-texto"><Icono nombre="map-pin" /> García Moreno E2-55, Quito</li>
            <li className="icono-texto"><Icono nombre="clock" /> <span>{horarioDeHoy()}</span></li>
          </ul>
        </div>
      </section>

      <section className="seccion" aria-labelledby="titulo-historia">
        <div className="contenedor dos-columnas">
          <div>
            <p className="antetitulo"><Icono nombre="flame" /> Nuestra cocina</p>
            <h2 id="titulo-historia">El fuego está en el corazón de todo lo que hacemos</h2>
            <p>En Domus Fuego celebramos el arte atemporal de la cocina a la leña: ingredientes de primera calidad que se encuentran con el humo, la llama y un sabor audaz.</p>
            <p>Somos el punto de encuentro donde dos culturas se fusionan a través del fuego: pasión argentina y raíces ecuatorianas en cada plato.</p>
            <Link to="/carta" className="enlace enlace--flecha">Conoce la carta completa</Link>
          </div>
          <img className="imagen-redondeada" src={recurso("img/marca/corte-humo.webp")} alt="Corte de carne recién salido de la parrilla, con humo y hierbas frescas" width="1000" height="1000" loading="lazy" />
        </div>
      </section>

      <section className="seccion seccion--crema" aria-labelledby="titulo-cortes">
        <div className="contenedor">
          <p className="antetitulo">Cortes uruguayos</p>
          <h2 id="titulo-cortes">Cortes premium, llevados a la perfección por el fuego</h2>
          <p className="subtitulo">Elegidos al detalle. Todos incluyen ensalada fresca y papas a elección.</p>
          <ul className="rejilla-tarjetas">
            {DESTACADOS.map((d) => (
              <li className="tarjeta-destacada" key={d.nombre}>
                <img src={recurso(`img/menu/${d.foto}.webp`)} alt="" width="640" height="480" loading="lazy" />
                <div className="tarjeta-destacada__cuerpo">
                  <h3>{d.nombre}</h3>
                  <p>250 g</p>
                  <p className="precio">{precio(precios.get(d.nombre) ?? d.respaldo)}</p>
                </div>
              </li>
            ))}
          </ul>
          <div className="centrado"><Link to="/carta" className="boton boton--rojo">Ver toda la carta</Link></div>
        </div>
      </section>

      <section className="seccion" aria-labelledby="titulo-experiencia">
        <div className="contenedor">
          <p className="antetitulo">La experiencia</p>
          <h2 id="titulo-experiencia">Del fuego a tu mesa</h2>
          <ul className="galeria">
            {GALERIA.map(([foto, alt]) => (
              <li key={foto}><img src={recurso(`img/galeria/${foto}.webp`)} alt={alt} loading="lazy" width="900" height="1125" /></li>
            ))}
          </ul>
        </div>
      </section>

      <section className="banda-reserva" aria-labelledby="titulo-banda">
        <div className="contenedor banda-reserva__contenido">
          <div>
            <h2 id="titulo-banda">¿Celebras algo especial?</h2>
            <p>Cumpleaños, aniversario o una cena de negocios: aparta tu mesa en menos de un minuto, sin llamadas.</p>
          </div>
          <Link to="/reservas" className="boton boton--dorado boton--grande">
            <Icono nombre="calendar-check" /> Reservar ahora
          </Link>
        </div>
      </section>

      <section className="seccion" aria-labelledby="titulo-visitanos">
        <div className="contenedor dos-columnas">
          <img className="imagen-redondeada" src={recurso("img/galeria/ambiente.webp")} alt="Salón de Domus Fuego con mesas preparadas y luces cálidas" width="900" height="562" loading="lazy" />
          <div>
            <p className="antetitulo">Visítanos</p>
            <h2 id="titulo-visitanos">En el corazón del centro de Quito</h2>
            <p className="icono-texto icono-texto--grande">
              <Icono nombre="map-pin" />
              <span>García Moreno E2-55, Quito 170901, Ecuador</span>
            </p>
            <Horario />
            <a className="boton boton--contorno" href={CONFIG.restaurante.mapa} target="_blank" rel="noopener noreferrer">
              <Icono nombre="map-pin" /> Cómo llegar <span className="sr-only">(abre Google Maps en otra pestaña)</span>
            </a>
          </div>
        </div>
      </section>
    </>
  );
}
