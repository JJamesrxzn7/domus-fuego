/* =========================================================================
   Carta (menú)
   - Muestra al instante la copia guardada y la actualiza con la base de datos.
   - Buscador sin tildes, filtro Comida/Bebidas y barra de categorías que sigue el scroll.
   ========================================================================= */
import { useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router';
import Icono, { recurso } from '../componentes/Icono.jsx';
import { precio, sinTildes } from '../nucleo/utilidades.js';
import useCarta from '../ganchos/useCarta.js';
import useTitulo from '../ganchos/useTitulo.js';

/* Foto de cada plato (archivos en public/img/menu). Si la base trae imagen_url, esa manda. */
const FOTOS = {
  'alitas x6': 'alitas', 'alitas x12': 'alitas', 'alitas x24': 'alitas',
  salchipapa: 'papas', 'papas tex-mex': 'papas', 'papas cheddar': 'papas',
  'hamburguesa simple': 'hamburguesa', 'hamburguesa cheddar': 'hamburguesa',
  'hamburguesa bacon': 'hamburguesa', 'hamburguesa doble': 'hamburguesa',
  'picaña': 'picana', 'colita de cuadril': 'cuadril', 'rib eye': 'ribeye',
  'parrillada personal': 'parrillada', 'parrillada personal completa': 'parrillada', 'parrillada para dos': 'parrillada-dos',
  'asado de pollo': 'asado-pollo', 'asado de carne': 'asado-carne', 'asado de cerdo': 'asado-cerdo',
  gaseosa: 'gaseosa', 'té helado': 'te-helado', 'agua mineral': 'agua-mineral', 'agua natural': 'agua-natural',
  'limonada de coco': 'limonada-coco', 'limonada de frutilla': 'limonada-frutilla',
  'limonada de hierbabuena': 'limonada-hierbabuena', 'limonada imperial': 'limonada-imperial', 'limonada clásica': 'limonada-clasica',
  'jugo de mora': 'jugo-mora', 'jugo de frutilla': 'jugo-frutilla', 'jugo de guanábana': 'jugo-guanabana', 'jugo de maracuyá': 'jugo-maracuya',
  'pilsener litro': 'pilsener', '3 pilsener de litro': 'pilsener', 'club litro': 'club', '3 club de litro': 'club',
  'moscow mule': 'moscow-mule', mojito: 'mojito', 'cuba libre': 'cuba-libre', margarita: 'margarita',
  paloma: 'paloma', 'tom collins': 'tom-collins', 'whisky sour': 'whisky-sour',
  'sangría (copa)': 'sangria', 'jarra de sangría': 'sangria',
  'nachos cheese': 'nachos-cheese', 'nachos tex-mex': 'nachos-texmex', 'tinto de verano': 'tinto-verano',
  'vodka tonic': 'vodka-tonic', 'destornillador (screwdriver)': 'destornillador', 'gin tonic': 'gin-tonic', 'gin fizz': 'gin-fizz',
  highball: 'highball', 'whisky americano': 'whisky', padrino: 'padrino', 'tequila sunrise': 'tequila-sunrise', 'piña colada': 'pina-colada',
};
const fotoDe = (p) => {
  if (p.imagen_url && /^(https:\/\/|\/?img\/)/.test(p.imagen_url)) return p.imagen_url.startsWith('https://') ? p.imagen_url : recurso(p.imagen_url.replace(/^\//, ''));
  const archivo = FOTOS[p.nombre.toLowerCase()];
  return archivo ? recurso(`img/menu/${archivo}.webp`) : null;
};

const BEBIDAS = ['bebidas soft', 'limonadas', 'jugos naturales', 'cervezas', 'vinos'];
const esBebida = (cat) => BEBIDAS.includes(cat.toLowerCase()) || cat.toLowerCase().startsWith('cócteles');
const ancla = (t) => 'cat-' + sinTildes(t).replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

/** Tarjeta de un plato. Si la foto no carga, se quita en lugar de mostrar un ícono roto. */
function Plato({ p, mostrarFoto }) {
  const [fotoRota, setFotoRota] = useState(false);
  const foto = mostrarFoto && !fotoRota ? fotoDe(p) : null;
  const opciones = p.opciones.filter((g) => g.modificadores.length && !g.modificadores.every((m) => p.detalle && p.detalle.includes(m.nombre)));
  return (
    <li className={`plato${foto ? '' : ' plato--sin-foto'}`}>
      {foto && <img className="plato__foto" src={foto} alt="" width="640" height="480" loading="lazy" decoding="async" onError={() => setFotoRota(true)} />}
      <div className="plato__cuerpo">
        <div className="plato__encabezado">
          <h3>{p.nombre}</h3>
          <p className="precio"><span className="sr-only">Precio: </span>{precio(p.precio)}</p>
        </div>
        {p.porcion && <p className="plato__porcion">{p.porcion}</p>}
        {p.detalle && <p className="plato__detalle">{p.detalle}</p>}
        {opciones.map((g) => (
          <p className="plato__opciones" key={g.grupo}>
            <strong>{`${g.minimo > 0 ? 'Elige' : 'Opcional'} · ${g.grupo.toLowerCase()}:`}</strong>
            {' ' + g.modificadores.map((m) => m.nombre + (m.precio_extra > 0 ? ` (+${precio(m.precio_extra)})` : '')).join(', ')}
          </p>
        ))}
      </div>
    </li>
  );
}

export default function Carta() {
  useTitulo('Carta · Domus Fuego', 'Carta de Domus Fuego: cortes uruguayos, parrilladas, alitas, hamburguesas, cócteles y más, con precios.');
  const { carta, respaldo } = useCarta();
  const [texto, setTexto] = useState(''); // lo que se ve en el buscador
  const [busqueda, setBusqueda] = useState(''); // lo que se aplica (con una pequeña espera)
  const [filtro, setFiltro] = useState('todo');
  const [activa, setActiva] = useState(null);
  const buscador = useRef(null);
  const contenido = useRef(null);
  const barra = useRef(null);
  const enlaces = useRef(new Map());

  // Pequeña espera para no repintar en cada tecla.
  useEffect(() => {
    const t = setTimeout(() => setBusqueda(texto), 150);
    return () => clearTimeout(t);
  }, [texto]);

  const visibles = useMemo(() => {
    const q = sinTildes(busqueda.trim());
    return carta
      .filter((c) => filtro === 'todo' || (filtro === 'bebidas') === esBebida(c.categoria))
      .map((c) => ({ ...c, productos: q ? c.productos.filter((p) => sinTildes(`${p.nombre} ${p.detalle || ''} ${c.categoria}`).includes(q)) : c.productos }))
      .filter((c) => c.productos.length);
  }, [carta, busqueda, filtro]);

  const total = visibles.reduce((n, c) => n + c.productos.length, 0);
  const filtrando = busqueda.trim() || filtro !== 'todo';
  const mensajeEstado =
    (filtrando ? `${total} ${total === 1 ? 'opción encontrada' : 'opciones encontradas'}.` : '') +
    (respaldo ? ' Mostrando la carta guardada; los precios pueden variar ligeramente.' : '');

  /* Resalta la categoría que se está viendo (la última cuyo título ya pasó bajo la barra).
     No se usa scrollIntoView(), porque también mueve la página y corta la inercia del
     touchpad o la rueda del mouse: solo se desplaza horizontalmente la propia barra. */
  useEffect(() => {
    let pendiente = 0;
    const marcar = () => {
      pendiente = 0;
      if (!barra.current || !contenido.current) return;
      const limite = barra.current.getBoundingClientRect().bottom + 24;
      let actual = null;
      for (const s of contenido.current.children) {
        if (s.getBoundingClientRect().top > limite) break; // las secciones están en orden
        actual = s.id;
      }
      setActiva(actual); // si no cambió, React no vuelve a dibujar
    };
    const alDesplazar = () => {
      if (!pendiente) pendiente = requestAnimationFrame(marcar);
    };
    marcar();
    window.addEventListener('scroll', alDesplazar, { passive: true });
    return () => {
      window.removeEventListener('scroll', alDesplazar);
      cancelAnimationFrame(pendiente);
    };
  }, [visibles]);

  // Centra en la barra el enlace de la categoría activa.
  useEffect(() => {
    const a = activa && enlaces.current.get(activa);
    const ul = barra.current?.querySelector('ul');
    if (!a || !ul) return;
    const r = a.getBoundingClientRect();
    const destino = ul.scrollLeft + (r.left - ul.getBoundingClientRect().left) - (ul.clientWidth - r.width) / 2;
    ul.scrollTo({ left: Math.max(0, destino), behavior: 'auto' });
  }, [activa]);

  const aplicarAhora = (e) => {
    e.preventDefault();
    setBusqueda(texto);
    requestAnimationFrame(() => contenido.current?.querySelector('.categoria h2')?.scrollIntoView({ block: 'start' }));
  };
  const limpiar = () => {
    setTexto('');
    setBusqueda('');
    buscador.current?.focus();
  };
  const verTodo = () => {
    limpiar();
    setFiltro('todo');
  };

  return (
    <>
      <section className="cabecera-pagina" aria-labelledby="titulo-carta">
        <div className="contenedor">
          <h1 id="titulo-carta" tabIndex={-1}>Nuestra carta</h1>
          <p className="subtitulo">Cortes a la parrilla, platos para compartir y bebidas de la casa.</p>

          <form className="herramientas-carta" role="search" onSubmit={aplicarAhora}>
            <div className="campo campo--busqueda">
              <label htmlFor="buscar">Buscar en la carta</label>
              <div className="campo__envoltura">
                <Icono nombre="search" clase="icono campo__icono" />
                <input
                  id="buscar" name="buscar" type="search" ref={buscador} value={texto}
                  placeholder="Ej.: picaña, mojito, alitas" maxLength={40} autoComplete="off" enterKeyHint="search"
                  onChange={(e) => setTexto(e.target.value.slice(0, 40))}
                />
                {texto && (
                  <button type="button" className="campo__limpiar" onClick={limpiar}>
                    <Icono nombre="x" />
                    <span className="sr-only">Borrar búsqueda</span>
                  </button>
                )}
              </div>
            </div>
            <fieldset className="selector-segmentado">
              <legend>Mostrar</legend>
              {[['todo', 'Todo'], ['comida', 'Comida'], ['bebidas', 'Bebidas']].map(([v, t]) => (
                <label className="selector-segmentado__opcion" key={v}>
                  <input type="radio" name="filtro" value={v} checked={filtro === v} onChange={() => setFiltro(v)} />
                  <span>{t}</span>
                </label>
              ))}
            </fieldset>
          </form>
          <p className="estado-carta" role="status" aria-live="polite">{mensajeEstado}</p>
        </div>
      </section>

      <nav className="barra-categorias" aria-label="Categorías de la carta" ref={barra} hidden={!visibles.length}>
        <ul className="contenedor">
          {visibles.map((c) => {
            const id = ancla(c.categoria);
            return (
              <li key={id}>
                <a href={`#${id}`} aria-current={activa === id ? 'true' : undefined} ref={(n) => (n ? enlaces.current.set(id, n) : enlaces.current.delete(id))}>
                  {c.categoria}
                </a>
              </li>
            );
          })}
        </ul>
      </nav>

      <div className="contenedor carta">
        <div ref={contenido}>
          {visibles.map((c) => {
            const id = ancla(c.categoria);
            // Si varios platos comparten foto (alitas x6/x12/x24), se muestra solo en el primero.
            const usadas = new Set();
            return (
              <section className="categoria" id={id} aria-labelledby={`${id}-t`} key={id}>
                <h2 id={`${id}-t`}>{c.categoria}</h2>
                {c.descripcion && <p className="categoria__nota">{c.descripcion}</p>}
                <ul className="rejilla-platos">
                  {c.productos.map((p) => {
                    const foto = fotoDe(p);
                    const mostrar = !usadas.has(foto);
                    if (foto) usadas.add(foto);
                    return <Plato key={p.id_producto} p={p} mostrarFoto={mostrar} />;
                  })}
                </ul>
              </section>
            );
          })}
        </div>

        {!visibles.length && (
          <div className="vacio">
            <h2>No encontramos «{busqueda.trim()}»</h2>
            <p>Prueba con otra palabra, por ejemplo «cerdo» o «limonada».</p>
            <button type="button" className="boton boton--contorno" onClick={verTodo}>Ver toda la carta</button>
          </div>
        )}

        <p className="nota-precios">Precios en dólares estadounidenses. ¿Tienes alguna alergia o restricción? Avísanos al reservar.</p>

        <aside className="banda-reserva banda-reserva--compacta" aria-labelledby="titulo-carta-reserva">
          <div className="banda-reserva__contenido">
            <h2 id="titulo-carta-reserva">¿Se te antojó? Te guardamos la mesa</h2>
            <Link to="/reservas" className="boton boton--dorado">
              <Icono nombre="calendar-check" /> Reservar mesa
            </Link>
          </div>
        </aside>
      </div>
    </>
  );
}
