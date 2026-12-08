/* =========================================================================
   Agregar productos a una factura: catálogo con fotos, búsqueda y
   categorías; luego cantidad, opciones (modificadores con mínimos y
   máximos) y observación. Se pueden agregar varios seguidos; al cerrar
   se recarga la factura si se agregó alguno.
   ========================================================================= */
import { useMemo, useRef, useState } from 'react';
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Dialogo from '../componentes/Dialogo.jsx';
import Icono, { recurso } from '../componentes/Icono.jsx';
import { todas } from '../logica/registros.js';

/* Fotos de la carta (las mismas de la web pública). */
const FOTOS = {
  'alitas x6': 'alitas', 'alitas x12': 'alitas', 'alitas x24': 'alitas', salchipapa: 'papas', 'papas tex-mex': 'papas', 'papas cheddar': 'papas',
  'hamburguesa simple': 'hamburguesa', 'hamburguesa cheddar': 'hamburguesa', 'hamburguesa bacon': 'hamburguesa', 'hamburguesa doble': 'hamburguesa',
  'picaña': 'picana', 'colita de cuadril': 'cuadril', 'rib eye': 'ribeye', 'parrillada personal': 'parrillada', 'parrillada personal completa': 'parrillada',
  'parrillada para dos': 'parrillada-dos', 'asado de pollo': 'asado-pollo', 'asado de carne': 'asado-carne', 'asado de cerdo': 'asado-cerdo',
  gaseosa: 'gaseosa', 'té helado': 'te-helado', 'agua mineral': 'agua-mineral', 'agua natural': 'agua-natural', 'limonada de coco': 'limonada-coco',
  'limonada de frutilla': 'limonada-frutilla', 'limonada de hierbabuena': 'limonada-hierbabuena', 'limonada imperial': 'limonada-imperial',
  'limonada clásica': 'limonada-clasica', 'jugo de mora': 'jugo-mora', 'jugo de frutilla': 'jugo-frutilla', 'jugo de guanábana': 'jugo-guanabana',
  'jugo de maracuyá': 'jugo-maracuya', 'pilsener litro': 'pilsener', '3 pilsener de litro': 'pilsener', 'club litro': 'club', '3 club de litro': 'club',
  'moscow mule': 'moscow-mule', mojito: 'mojito', 'cuba libre': 'cuba-libre', margarita: 'margarita', paloma: 'paloma', 'tom collins': 'tom-collins',
  'whisky sour': 'whisky-sour', 'sangría (copa)': 'sangria', 'jarra de sangría': 'sangria',
  'nachos cheese': 'nachos-cheese', 'nachos tex-mex': 'nachos-texmex', 'tinto de verano': 'tinto-verano',
  'vodka tonic': 'vodka-tonic', 'destornillador (screwdriver)': 'destornillador', 'gin tonic': 'gin-tonic', 'gin fizz': 'gin-fizz',
  highball: 'highball', 'whisky americano': 'whisky', padrino: 'padrino', 'tequila sunrise': 'tequila-sunrise', 'piña colada': 'pina-colada',
};
/* Sin foto propia no se inventa una (un vino no puede salir con un corte de carne):
   se muestra un recuadro con el ícono de cocina o de bebida. */
export function foto(p) {
  if (p.pro_imagen_url && /^https:\/\//.test(p.pro_imagen_url)) return p.pro_imagen_url;
  const f = FOTOS[String(p.pro_descripcion || '').toLowerCase()];
  return f ? recurso(`img/menu/${f}.webp`) : null;
}
function FotoProducto({ p }) {
  const [rota, setRota] = useState(false);
  const src = foto(p);
  if (src && !rota) return <img src={src} alt="" loading="lazy" width={160} height={120} onError={() => setRota(true)} />;
  return (
    <span className="producto-boton__sin-foto" aria-hidden="true">
      <Icono nombre={p.pro_area_preparacion === 'COC' ? 'utensils' : 'glass-water'} />
    </span>
  );
}

function AgregarProducto({ app, nombre, factura, catalogo, cerrar }) {
  const { productos, grupos, mods, pxg, categorias } = catalogo;
  const [categoria, setCategoria] = useState('');
  const [texto, setTexto] = useState('');
  const [buscar, setBuscar] = useState('');
  const [producto, setProducto] = useState(null);
  const [cantidad, setCantidad] = useState(1);
  const [elegidos, setElegidos] = useState({}); // {id_grupo: [id_modificador]}
  const [errGrupo, setErrGrupo] = useState({});
  const [obs, setObs] = useState('');
  const [alerta, setAlerta] = useState('');
  const [agregando, setAgregando] = useState(false);
  const agregados = useRef(0);
  const temporizador = useRef(null);
  const campoBuscar = useRef(null);
  const campoObs = useRef(null);
  const paso2 = useRef(null);
  const catalogoRef = useRef(null);
  const { anunciar } = app;

  const lista = productos.filter((p) => (!categoria || p.id_categoria === categoria) && (!buscar || DF.sinTildes(p.pro_descripcion).includes(buscar)));

  const gruposDe = useMemo(() => (p) => pxg
    .filter((x) => x.id_producto === p.id_producto).sort((a, b) => a.pxg_orden - b.pxg_orden)
    .map((x) => grupos.find((g) => g.id_grupo === x.id_grupo)).filter(Boolean)
    .map((g) => ({ ...g, mods: mods.filter((m) => m.id_grupo === g.id_grupo).sort((a, b) => a.mod_orden - b.mod_orden) })), [pxg, grupos, mods]);
  const gruposActuales = producto ? gruposDe(producto) : [];
  const todosElegidos = Object.values(elegidos).flat();
  const extra = todosElegidos.reduce((s, id) => s + Number(mods.find((m) => m.id_modificador === id)?.mod_precio_extra || 0), 0);

  function elegir(p) {
    setProducto(p);
    setCantidad(1);
    setErrGrupo({});
    // En grupos de una sola opción obligatoria, la primera ya queda elegida.
    const inicial = {};
    for (const g of gruposDe(p)) inicial[g.id_grupo] = g.gmo_max_seleccion === 1 && g.gmo_min_seleccion === 1 && g.mods.length ? [g.mods[0].id_modificador] : [];
    setElegidos(inicial);
    setTimeout(() => paso2.current?.scrollIntoView({ block: 'nearest', behavior: 'smooth' }), 0);
  }

  function marcar(g, id, si) {
    setErrGrupo((e) => ({ ...e, [g.id_grupo]: null }));
    setElegidos((actual) => {
      const previo = actual[g.id_grupo] || [];
      if (g.gmo_max_seleccion === 1) return { ...actual, [g.id_grupo]: [id] };
      if (si && previo.length >= g.gmo_max_seleccion) {
        anunciar(`Máximo ${g.gmo_max_seleccion} opciones en ${g.gmo_nombre}.`);
        return actual;
      }
      return { ...actual, [g.id_grupo]: si ? [...previo, id] : previo.filter((x) => x !== id) };
    });
  }

  async function agregar() {
    setAlerta('');
    if (!producto) {
      setAlerta('Elige un producto del catálogo.');
      catalogoRef.current?.querySelector('button')?.focus();
      return;
    }
    for (const g of gruposActuales) {
      const n = (elegidos[g.id_grupo] || []).length;
      if (n < g.gmo_min_seleccion || n > g.gmo_max_seleccion) {
        const cuantos = g.gmo_min_seleccion === g.gmo_max_seleccion ? g.gmo_min_seleccion : `entre ${g.gmo_min_seleccion} y ${g.gmo_max_seleccion}`;
        setErrGrupo({ [g.id_grupo]: `Elige ${cuantos} en "${g.gmo_nombre}".` });
        paso2.current?.querySelector(`[data-grupo="${g.id_grupo}"] input`)?.focus();
        return;
      }
    }
    if (/[<>]/.test(obs)) {
      setAlerta('La observación no puede tener < ni >.');
      campoObs.current?.focus();
      return;
    }
    setAgregando(true);
    try {
      const r = await DF.api.accion(nombre, {
        id_factura: factura.id_factura, id_producto: producto.id_producto, pxf_cantidad: cantidad,
        modificadores: todosElegidos, pxf_observacion: obs.trim() || null,
      });
      agregados.current++;
      app.aviso(r.mensaje, 'ok', 3000);
      setProducto(null);
      setObs('');
      campoBuscar.current?.focus();
    } catch (err) {
      if (err.pista === 'SESION') return app.error(err);
      setAlerta(err.message || 'No se pudo agregar.');
    } finally {
      setAgregando(false);
    }
  }

  return (
    <Dialogo
      titulo="Agregar producto"
      descripcion={`Factura ${factura.id_factura}. Puedes agregar varios seguidos.`}
      ancho
      alCancelar={() => cerrar(agregados.current)}
      alEnviar={agregar}
      pie={
        <>
          <Boton texto="Cerrar" alClic={() => cerrar(agregados.current)} />
          <Boton tipo="submit" texto="Agregar a la factura" tono="primario" icono="plus" ocupado={agregando} textoOcupado="Agregando…" />
        </>
      }
    >
      <div role="alert">
        {alerta && <div className="alerta alerta--error"><Icono nombre="circle-alert" /><p>{alerta}</p></div>}
      </div>
      <div className="herramientas" style={{ padding: '0 0 0.75rem', border: 0 }}>
        <div className="campo herramientas__buscar">
          <label htmlFor="pv-buscar">Buscar producto</label>
          <Icono nombre="search" />
          <input
            id="pv-buscar"
            ref={campoBuscar}
            type="search"
            maxLength={40}
            autoComplete="off"
            placeholder="Ej.: picaña, mojito…"
            value={texto}
            onChange={(e) => {
              const v = e.target.value;
              setTexto(v);
              clearTimeout(temporizador.current);
              temporizador.current = setTimeout(() => setBuscar(DF.sinTildes(v.trim())), 200);
            }}
          />
        </div>
        <fieldset className="chips">
          <legend>Categoría</legend>
          {[{ v: '', t: 'Todas' }, ...categorias].map((c) => (
            <label key={c.v} className="chip">
              <input type="radio" name="pv-cat" value={c.v} checked={categoria === c.v} onChange={() => setCategoria(c.v)} />
              <span>{c.t}</span>
            </label>
          ))}
        </fieldset>
      </div>
      <p className="sr-only" role="status">{lista.length} productos</p>
      <ul className="catalogo" aria-label="Productos" ref={catalogoRef}>
        {lista.map((p) => (
          <li key={p.id_producto}>
            <button type="button" className="producto-boton" aria-pressed={producto?.id_producto === p.id_producto} onClick={() => elegir(p)}>
              <FotoProducto p={p} />
              <strong>{p.pro_descripcion}</strong>
              <span>{DF.moneda(p.pro_precio_venta)}</span>
            </button>
          </li>
        ))}
        {!lista.length && <li className="vacio-estado" style={{ gridColumn: '1/-1' }}>No hay productos con ese nombre.</li>}
      </ul>

      <div className="pv-detalle" hidden={!producto} ref={paso2}>
        {producto && (
          <>
            <div className="campo">
              <span className="etiqueta-lectura" id="pv-cant-l">Cantidad</span>
              <div className="contador-cantidad" role="group" aria-labelledby="pv-cant-l">
                <Boton texto="Quitar uno" icono="minus" soloIcono deshabilitado={cantidad <= 1} alClic={() => setCantidad((c) => Math.max(1, c - 1))} />
                <output aria-live="polite" id="pv-cant">{cantidad}</output>
                <Boton texto="Agregar uno" icono="plus" soloIcono deshabilitado={cantidad >= 99} alClic={() => setCantidad((c) => Math.min(99, c + 1))} />
              </div>
            </div>
            {gruposActuales.map((g) => {
              const unica = g.gmo_max_seleccion === 1;
              const marcados = elegidos[g.id_grupo] || [];
              return (
                <fieldset key={g.id_grupo} className="campo pv-grupo" data-grupo={g.id_grupo} style={{ border: 0, padding: 0, margin: '0.75rem 0' }}>
                  <legend>
                    {g.gmo_nombre}{' '}
                    {g.gmo_min_seleccion > 0 ? <span className="requerido" aria-hidden="true">*</span> : <span className="opcional">(opcional)</span>}
                  </legend>
                  <p className="campo__ayuda">
                    {g.gmo_min_seleccion === g.gmo_max_seleccion ? `Elige ${g.gmo_max_seleccion}.` : `Elige de ${g.gmo_min_seleccion} a ${g.gmo_max_seleccion}.`}
                  </p>
                  <div className="segmentado">
                    {g.mods.map((m) => (
                      <label key={m.id_modificador}>
                        <input
                          type={unica ? 'radio' : 'checkbox'}
                          name={'pv-g-' + g.id_grupo}
                          value={m.id_modificador}
                          checked={marcados.includes(m.id_modificador)}
                          onChange={(e) => marcar(g, m.id_modificador, e.target.checked)}
                        />
                        <span>{m.mod_nombre}{Number(m.mod_precio_extra) > 0 ? ` (+${DF.moneda(m.mod_precio_extra)})` : ''}</span>
                      </label>
                    ))}
                  </div>
                  {errGrupo[g.id_grupo] && <p className="error-campo">{errGrupo[g.id_grupo]}</p>}
                </fieldset>
              );
            })}
            <div className="campo">
              <label htmlFor="pv-obs">Observación <span className="opcional">(opcional)</span></label>
              <input id="pv-obs" ref={campoObs} type="text" maxLength={150} autoComplete="off" placeholder="Ej.: sin cebolla" value={obs} onChange={(e) => setObs(e.target.value)} />
            </div>
            <p className="pv-resumen" aria-live="polite">
              {cantidad} × {producto.pro_descripcion} = {DF.moneda((Number(producto.pro_precio_venta) + extra) * cantidad)}
            </p>
          </>
        )}
      </div>
    </Dialogo>
  );
}

export async function abrirAgregarProducto(app, nombre, ctx, terminar) {
  let catalogo;
  try {
    const [productos, grupos, mods, pxg, categorias] = await Promise.all([
      todas('productos_menu', { estado_prod: 'ACT' }), todas('grupos_modificadores', { estado_gmo: 'ACT' }), todas('modificadores', { estado_mod: 'ACT' }),
      todas('productosxgrupos'), DF.api.opciones('categorias', '', { cat_tipo: 'MEN' }),
    ]);
    catalogo = { productos: productos.filas, grupos: grupos.filas, mods: mods.filas, pxg: pxg.filas, categorias };
  } catch (e) {
    app.error(e, 'catálogo');
    return null;
  }
  const agregados = await app.abrir((cerrar) => (
    <AgregarProducto app={app} nombre={nombre} factura={ctx.doc} catalogo={catalogo} cerrar={cerrar} />
  ));
  if (agregados) terminar({ mensaje: `Se agregaron ${agregados} producto(s) a la factura.` });
  return agregados;
}
