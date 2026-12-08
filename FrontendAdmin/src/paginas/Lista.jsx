/* =========================================================================
   Listado genérico para las 53 tablas (antes vistas.lista):
   búsqueda (con espera de 300 ms), filtro por estado, filtros por columnas
   de lista, rango de fechas, orden por columna, paginación, exportación
   CSV y acciones por fila. Los filtros de cada tabla se recuerdan al
   volver a ella durante la sesión.
   ========================================================================= */
import { Fragment, useEffect, useRef, useState } from 'react';
import { useParams, useSearchParams } from 'react-router';
import DF, { CONFIG } from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Icono from '../componentes/Icono.jsx';
import FilaTabla from '../componentes/FilaTabla.jsx';
import { Cabecera, EsqueletoFilas, Vacio } from '../componentes/Valores.jsx';
import { useApp } from '../contexto/Sesion.jsx';
import usePagina from '../ganchos/usePagina.js';
import { abrirRegistro, ejecutarAccion } from '../formularios/acciones.jsx';
import { colEstado, esNumerico, meta, pkSimple, rutaFicha, textoLista, textoValor } from '../logica/registros.js';
import { NoEncontrada, SinPermiso } from './Avisos.jsx';

/** Filtros recordados por tabla (viven mientras la pestaña esté abierta). */
const estadoListas = {};
const VACIO = { buscar: '', estado: '', pagina: 1, orden: null, dir: 'asc', desde: '', hasta: '', extra: {} };

export default function Lista() {
  const { modulo, tabla } = useParams();
  const app = useApp();
  const mod = DF.modulos.find((m) => m.id === modulo);
  if (!mod || !DF.todasDe(mod).includes(tabla)) return <NoEncontrada />;
  if (!app.puedeVer(tabla)) return <SinPermiso modulo={mod} tabla={tabla} />;
  return <ContenidoLista key={tabla} t={tabla} mod={mod} />;
}

/** Botones de "crear": proceso especial de la tabla o formulario genérico. */
function BotonesCrear({ app, t, alCrear }) {
  const procesos = Object.entries(DF.accionesUI).filter(([n, a]) => a.tabla === t && a.crea && app.puedeAccion(n));
  if (procesos.length) {
    return procesos.map(([n, a]) => (
      <Boton key={n} texto={a.texto} tono="primario" icono={a.icono} alClic={() => { ejecutarAccion(app, n, { alTerminar: (r) => alCrear(r?.id) }); }} />
    ));
  }
  if (!meta(t).c || !app.puedeEscribir(t)) return null;
  return (
    <Boton
      texto={`Nuevo: ${DF.tablas[t].s}`} tono="primario" icono="plus"
      alClic={() => { abrirRegistro(app, t, { alGuardar: (k) => alCrear(k && pkSimple(t) ? k[meta(t).pk[0]] : null) }); }}
    />
  );
}

function ContenidoLista({ t, mod }) {
  const app = useApp();
  const info = DF.tablas[t];
  const m = meta(t);
  const ce = colEstado(t);
  const columnas = (info.lista || m.columnas.slice(0, 6).map((c) => c.n)).filter((c) => DF.columna(t, c));
  const listaCols = columnas.filter((c) => c !== ce && DF.tipoControl(DF.columna(t, c)) === 'lista');
  const [params] = useSearchParams();
  const estadoUrl = params.get('estado');

  const [est, setEst] = useState(() => {
    const e = { ...VACIO, ...(estadoListas[t] || {}) };
    if (estadoUrl !== null && /^[A-Z]{0,3}$/.test(estadoUrl)) Object.assign(e, { estado: estadoUrl, pagina: 1 });
    return e;
  });
  const [texto, setTexto] = useState(est.buscar);
  const [datos, setDatos] = useState(null);
  const [error, setError] = useState('');
  const [cargando, setCargando] = useState(true);
  const [version, setVersion] = useState(0);
  const solicitud = useRef(0);
  const desplazar = useRef(false);
  const tablaRef = useRef(null);
  const buscarRef = useRef(null);
  const espera = useRef(null);

  usePagina({ titulo: info.t, migas: [{ t: mod.nombre, a: '/' + mod.id }, { t: info.t }] });

  const cambiar = (cambios) => setEst((e) => ({ ...e, pagina: 1, ...cambios }));
  const recargar = () => setVersion((v) => v + 1);
  const alCrear = (id) => (id && pkSimple(t) ? app.ir(rutaFicha(t, id)) : recargar());

  // Un enlace con ?estado= (desde el tablero) cambia el filtro.
  useEffect(() => {
    if (estadoUrl !== null && /^[A-Z]{0,3}$/.test(estadoUrl)) setEst((e) => (e.estado === estadoUrl ? e : { ...e, estado: estadoUrl, pagina: 1 }));
  }, [estadoUrl]);

  useEffect(() => { estadoListas[t] = est; }, [t, est]);

  const filtros = {};
  const extraEstado = (info.estadosExtra || []).find((x) => x.v === est.estado);
  if (extraEstado) Object.assign(filtros, extraEstado.filtros); // ej. "Vencidos por dar de baja" en lotes
  else if (ce && est.estado) filtros[ce] = est.estado;
  for (const [k, v] of Object.entries(est.extra)) if (v) filtros[k] = v;
  const hayFiltro = Boolean(est.buscar || est.estado || est.desde || est.hasta || Object.values(est.extra).some(Boolean));
  /* Agrupar (recetas por plato, etc.): mientras no se ordene por otra columna,
     las filas salen juntas bajo el nombre del plato y esa columna no se repite. */
  const grupo = info.agrupar && (!est.orden || est.orden === info.agrupar) ? info.agrupar : null;
  const vistaCols = grupo ? columnas.filter((c) => c !== grupo) : columnas;
  const consulta = { buscar: est.buscar, filtros, orden: est.orden || info.agrupar || null, dir: est.dir, desde: est.desde, hasta: est.hasta };
  const claveConsulta = JSON.stringify({ ...consulta, pagina: est.pagina });

  /* ---------- Carga ---------- */
  useEffect(() => {
    const yo = ++solicitud.current;
    setCargando(true);
    DF.api.listar(t, { ...consulta, pagina: est.pagina, limite: grupo ? 100 : CONFIG.porPagina || 25 })
      .then((r) => {
        if (yo !== solicitud.current) return;
        const paginas = Math.max(1, Math.ceil(r.total / r.limite));
        if (est.pagina > paginas) return setEst((e) => ({ ...e, pagina: paginas }));
        setDatos(r);
        setError('');
        setCargando(false);
        if (desplazar.current) {
          desplazar.current = false;
          tablaRef.current?.scrollIntoView({ block: 'start', behavior: 'smooth' });
        }
      })
      .catch((e) => {
        if (yo !== solicitud.current) return;
        setError(app.error(e, 'listar ' + t));
        setCargando(false);
      });
  }, [claveConsulta, version]); // eslint-disable-line react-hooks/exhaustive-deps

  const ordenar = (c) => setEst((e) => (e.orden === c ? { ...e, dir: e.dir === 'asc' ? 'desc' : 'asc' } : { ...e, orden: c, dir: 'asc' }));
  const irPagina = (p) => { desplazar.current = true; setEst((e) => ({ ...e, pagina: p })); };
  const limpiar = () => {
    setTexto('');
    setEst({ ...VACIO, orden: est.orden, dir: est.dir });
    buscarRef.current?.focus();
  };
  const cambiarFecha = (k, valor) => {
    const v = /^\d{4}-\d{2}-\d{2}$/.test(valor) ? valor : '';
    const nuevo = { ...est, [k]: v };
    if (nuevo.desde && nuevo.hasta && nuevo.desde > nuevo.hasta) return app.aviso('"Desde" no puede ser posterior a "Hasta".', 'info');
    cambiar({ [k]: v });
  };

  const paginas = datos ? Math.max(1, Math.ceil(datos.total / datos.limite)) : 1;
  const desde = datos?.total ? (datos.pagina - 1) * datos.limite + 1 : 0;
  const hasta = datos ? Math.min(datos.total, datos.pagina * datos.limite) : 0;
  const ncol = vistaCols.length + 1;

  let cuerpo;
  if (error) {
    cuerpo = (
      <tbody><tr><td className="vacio" colSpan={ncol}>
        <Vacio texto={error} icono="circle-alert"><Boton texto="Reintentar" icono="refresh-cw" alClic={recargar} /></Vacio>
      </td></tr></tbody>
    );
  } else if (!datos) {
    cuerpo = <EsqueletoFilas columnas={ncol} />;
  } else if (!datos.filas.length) {
    cuerpo = (
      <tbody><tr><td className="vacio" colSpan={ncol}>
        <Vacio
          texto={hayFiltro ? 'No hay resultados con esos filtros. Prueba con otra búsqueda o limpia los filtros.' : `Aún no hay ${info.t.toLowerCase()} registrados.`}
          icono={hayFiltro ? 'search' : 'list'}
        />
      </td></tr></tbody>
    );
  } else {
    cuerpo = (
      <tbody>
        {datos.filas.map((fila, i) => {
          const clave = m.pk.map((c) => fila[c]).join('|');
          const filaVista = <FilaTabla key={clave} app={app} t={t} fila={fila} columnas={vistaCols} etiquetas={datos.etiquetas} recargar={recargar} />;
          if (!grupo || (i > 0 && datos.filas[i - 1][grupo] === fila[grupo])) return filaVista;
          const valor = String(fila[grupo] ?? '').trim();
          return (
            <Fragment key={'g-' + clave}>
              <tr className="fila-grupo">
                <th scope="colgroup" colSpan={ncol}>{datos.etiquetas?.[grupo]?.[valor] || valor || '—'}</th>
              </tr>
              {filaVista}
            </Fragment>
          );
        })}
      </tbody>
    );
  }

  const selectFiltro = (c, opciones, textoTodos) => {
    const id = `f-${t}-${c}`;
    return (
      <div className="campo" key={c}>
        <label htmlFor={id}>{DF.etiqueta(c)}</label>
        <select id={id} value={est.extra[c] || ''} onChange={(e) => cambiar({ extra: { ...est.extra, [c]: e.target.value } })}>
          <option value="">{textoTodos}</option>
          {opciones.map(([v, tx]) => <option key={v} value={v}>{tx}</option>)}
        </select>
      </div>
    );
  };

  return (
    <>
      <Cabecera
        modulo={mod}
        titulo={info.t}
        descripcion={info.d}
        acciones={
          <>
            <Boton texto="Exportar CSV" icono="download" textoOcupado="Preparando…" alClic={() => exportarCsv(app, t, consulta, columnas)} />
            <BotonesCrear app={app} t={t} alCrear={alCrear} />
          </>
        }
      />
      <section className="tarjeta" aria-labelledby="titulo-vista">
        {/* ---------- Herramientas ---------- */}
        <div className="herramientas" role="search" aria-label={`Filtrar ${info.t.toLowerCase()}`}>
          <div className="campo herramientas__buscar">
            <label htmlFor={'buscar-' + t}>Buscar</label>
            <Icono nombre="search" />
            <input
              id={'buscar-' + t}
              ref={buscarRef}
              type="search"
              maxLength={60}
              autoComplete="off"
              placeholder="Nombre, código, descripción…"
              value={texto}
              onChange={(e) => {
                const v = e.target.value;
                setTexto(v);
                clearTimeout(espera.current);
                espera.current = setTimeout(() => cambiar({ buscar: v.trim() }), 300);
              }}
            />
          </div>
          {ce && (
            <fieldset className="chips">
              <legend>Estado</legend>
              {[['', 'Todos'], ...(DF.reglasColumna(DF.columna(t, ce)).lista || []).map((x) => [x, (DF.estados[x] || [x])[0]]), ...(info.estadosExtra || []).map((x) => [x.v, x.t])].map(([v, tx]) => (
                <label key={v} className="chip">
                  <input type="radio" name={'estado-' + t} value={v} checked={est.estado === v} onChange={() => cambiar({ estado: v })} />
                  <span>{tx}</span>
                </label>
              ))}
            </fieldset>
          )}
          {listaCols.map((c) => selectFiltro(c, DF.reglasColumna(DF.columna(t, c)).lista.map((v) => [v, textoLista(c, v)]), 'Todos'))}
          {t === 'log_auditoria' && [
            ['log_accion', DF.valores.log_accion],
            ['log_tablaafectada', Object.fromEntries(Object.keys(DF.tablas).map((x) => [x.toUpperCase(), DF.tablas[x].t]))],
          ].map(([c, opciones]) => selectFiltro(c, Object.entries(opciones).sort((a, b) => a[1].localeCompare(b[1], 'es')), 'Todas'))}
          {m.f && [['desde', 'Desde'], ['hasta', 'Hasta']].map(([k, tx]) => (
            <div className="campo" key={k}>
              <label htmlFor={`${k}-${t}`}>{tx}</label>
              <input id={`${k}-${t}`} type="date" min="2000-01-01" max="2100-12-31" value={est[k]} onChange={(e) => cambiarFecha(k, e.target.value)} />
            </div>
          ))}
          {hayFiltro && <Boton texto="Limpiar filtros" icono="rotate-ccw" clase="boton--texto" alClic={limpiar} />}
        </div>

        {/* ---------- Tabla ---------- */}
        <div className="resumen-lista">
          <span role="status" aria-live="polite">
            {datos ? (datos.total ? `Mostrando ${desde}–${hasta} de ${datos.total} ${datos.total === 1 ? 'registro' : 'registros'}` : 'Sin registros') : ''}
          </span>
        </div>
        <div className="tabla-envoltura">
          <table className="datos" ref={tablaRef} aria-busy={cargando || undefined}>
            <caption className="sr-only">{info.t}. Los encabezados con botón permiten ordenar.</caption>
            <thead>
              <tr>
                {vistaCols.map((c) => {
                  const activo = est.orden === c;
                  return (
                    <th
                      key={c}
                      scope="col"
                      className={esNumerico(t, c) ? 'num' : undefined}
                      aria-sort={activo ? (est.dir === 'asc' ? 'ascending' : 'descending') : undefined}
                    >
                      <button type="button" onClick={() => ordenar(c)}>
                        {DF.etiqueta(c)}
                        <Icono nombre={activo ? (est.dir === 'asc' ? 'arrow-up' : 'arrow-down') : 'arrow-up-down'} />
                      </button>
                    </th>
                  );
                })}
                <th scope="col" className="acciones"><span className="sr-only">Acciones</span></th>
              </tr>
            </thead>
            {cuerpo}
          </table>
        </div>
        <nav className="paginacion" aria-label="Paginación" hidden={paginas <= 1}>
          <span>Página {est.pagina} de {paginas}</span>
          <div className="paginacion__botones">
            <Boton texto="Primera página" icono="chevrons-left" soloIcono chico deshabilitado={est.pagina <= 1} alClic={() => irPagina(1)} />
            <Boton texto="Página anterior" icono="chevron-left" soloIcono chico deshabilitado={est.pagina <= 1} alClic={() => irPagina(est.pagina - 1)} />
            <Boton texto="Página siguiente" icono="chevron-right" soloIcono chico deshabilitado={est.pagina >= paginas} alClic={() => irPagina(est.pagina + 1)} />
            <Boton texto="Última página" icono="chevrons-right" soloIcono chico deshabilitado={est.pagina >= paginas} alClic={() => irPagina(paginas)} />
          </div>
        </nav>
      </section>
    </>
  );
}

/* =========================== CSV =========================== */
/** Descarga todo lo filtrado (hasta 5 000 filas) en CSV separado por ";" con BOM para Excel. */
async function exportarCsv(app, t, consulta, columnas) {
  try {
    const filas = [];
    const etiquetas = {};
    for (let p = 1; p <= 50; p++) {
      const r = await DF.api.listar(t, { ...consulta, pagina: p, limite: 100 });
      filas.push(...r.filas);
      for (const [c, mapa] of Object.entries(r.etiquetas)) etiquetas[c] = { ...(etiquetas[c] || {}), ...mapa };
      if (p * 100 >= r.total) break;
    }
    const celda = (v) => {
      let s = v === null || v === undefined ? '' : String(v);
      if (/^[=+\-@]/.test(s)) s = "'" + s; // evita fórmulas al abrir en Excel
      return /[";\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
    };
    const texto = (c, v) => (esNumerico(t, c) && v !== null && v !== undefined ? String(v) : textoValor(t, c, v, etiquetas));
    const lineas = [
      columnas.map((c) => celda(DF.etiqueta(c))).join(';'),
      ...filas.map((f) => columnas.map((c) => celda(texto(c, f[c]))).join(';')),
    ];
    const blob = new Blob(['﻿' + lineas.join('\r\n')], { type: 'text/csv;charset=utf-8' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${t}-${DF.ahora().fecha}.csv`;
    document.body.append(a);
    a.click();
    setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
    app.aviso(`Se exportaron ${filas.length} registros.`, 'ok');
  } catch (e) {
    app.error(e, 'exportar');
  }
}
