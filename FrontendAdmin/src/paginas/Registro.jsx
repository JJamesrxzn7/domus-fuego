/* =========================================================================
   Ficha de un registro (antes vistas.registro):
   - Barra de proceso: estado actual, editar, acciones del documento según
     su estado (aprobar, anular…) y eliminar/inactivar.
   - Datos del registro con enlaces a los registros relacionados.
   - Secciones especiales: "Qué cambió" (auditoría) y matriz de permisos (roles).
   - Líneas del documento / registros relacionados, con sus acciones y totales.
   - Historial de auditoría del registro, cargado al pedirlo.
   ========================================================================= */
import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router';
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Ficha from '../componentes/Ficha.jsx';
import FilaTabla from '../componentes/FilaTabla.jsx';
import Icono from '../componentes/Icono.jsx';
import { Cabecera, Estado, Totales, Vacio } from '../componentes/Valores.jsx';
import { useApp } from '../contexto/Sesion.jsx';
import usePagina from '../ganchos/usePagina.js';
import { abrirRegistro, borrarRegistro, ejecutarAccion } from '../formularios/acciones.jsx';
import Diferencias from '../especiales/Diferencias.jsx';
import MatrizPermisos from '../especiales/MatrizPermisos.jsx';
import {
  accionesDe, aplanar, colEstado, enlaceHijo, esNumerico, mayus, meta, nombreRegistro, puedeBorrar, puedeEditar,
  rutaFicha, rutaLista, textoEstado, textoLista,
} from '../logica/registros.js';
import { NoEncontrada, SinPermiso } from './Avisos.jsx';

export default function Registro() {
  const { modulo, tabla, id } = useParams();
  const app = useApp();
  const mod = DF.modulos.find((m) => m.id === modulo);
  if (!mod || !DF.todasDe(mod).includes(tabla)) return <NoEncontrada />;
  if (!app.puedeVer(tabla)) return <SinPermiso modulo={mod} tabla={tabla} />;
  if (meta(tabla).pk.length !== 1 || id.length > 40) return <NoEncontrada />;
  return <ContenidoRegistro key={tabla + '/' + id} t={tabla} id={id} mod={mod} />;
}

function ContenidoRegistro({ t, id, mod }) {
  const app = useApp();
  const info = DF.tablas[t];
  const m = meta(t);
  const [r, setR] = useState(null); // {fila, etiquetas}
  const [error, setError] = useState('');
  const [version, setVersion] = useState(0);
  const fila = r?.fila;
  const nombre = fila ? nombreRegistro(t, fila) : id;

  usePagina({
    titulo: fila ? `${mayus(info.s)} ${nombre}` : mayus(info.s),
    migas: [{ t: mod.nombre, a: '/' + mod.id }, { t: info.t, a: rutaLista(t) }, { t: nombre }],
    listo: Boolean(r || error),
  });

  useEffect(() => {
    let vivo = true;
    DF.api.obtener(t, { [m.pk[0]]: id })
      .then((x) => {
        if (!vivo) return;
        setR(x);
        setError('');
        // Al recargar después de una acción, el foco vuelve al título.
        if (version > 0) setTimeout(() => document.getElementById('titulo-vista')?.focus(), 0);
      })
      .catch((e) => vivo && setError(app.error(e, 'obtener ' + t)));
    return () => { vivo = false; };
  }, [version]); // eslint-disable-line react-hooks/exhaustive-deps

  // Algunas acciones miran las líneas del documento (ej. "Enviar a cocina/barra" solo
  // si hay algo por enviar). Se cargan aparte; sin ellas el servidor valida igual.
  const tLineas = Object.values(DF.accionesUI).find((a) => a.tabla === t && a.lineas)?.lineas;
  const [lineas, setLineas] = useState(null);
  const [etiquetasLineas, setEtiquetasLineas] = useState({});
  useEffect(() => {
    if (!tLineas) return undefined;
    let vivo = true;
    const filtros = Object.fromEntries(enlaceHijo(t, tLineas).map(([hc]) => [hc, id]));
    DF.api.listar(tLineas, { filtros, limite: 500 })
      .then((x) => { if (vivo) { setLineas(x.filas); setEtiquetasLineas(x.etiquetas || {}); } })
      .catch(() => vivo && setLineas(null));
    return () => { vivo = false; };
  }, [version]); // eslint-disable-line react-hooks/exhaustive-deps

  const recargar = () => setVersion((v) => v + 1);
  const volver = <Boton texto={`Volver a ${info.t}`} icono="chevron-left" a={rutaLista(t)} />;

  if (error && !r) {
    return (
      <>
        <Cabecera modulo={mod} titulo={mayus(info.s)} acciones={volver} />
        <div className="tarjeta"><Vacio texto={error} icono="circle-alert" /></div>
      </>
    );
  }
  if (!r) {
    return (
      <div className="tarjeta tarjeta__cuerpo" aria-busy="true">
        <div className="esqueleto" style={{ width: '40%', height: '1.6rem', marginBottom: '1rem' }} />
        <div className="esqueleto" />
      </div>
    );
  }

  const { etiquetas } = r;
  const ce = colEstado(t);
  const procesos = accionesDe(app, t, fila, (a) => !a.porLinea && !a.linea);
  const editar = puedeEditar(app, t, fila);
  const borrable = puedeBorrar(app, t, fila);
  const motivoDe = (a) => {
    const l = a.lineas ? lineas : null;
    const motivo = (a.requiere || []).find(([cumple]) => !cumple(fila, l))?.[1];
    return typeof motivo === 'function' ? motivo(fila, l) : motivo;
  };
  // Documento de una sola línea: el proceso abre directo el formulario de esa línea.
  const unaLinea = (a) => (a.unaLinea && lineas?.length === 1 ? a.unaLinea : null);
  const ejecutar = (n) => {
    const a = DF.accionesUI[n];
    const u = unaLinea(a);
    if (u) {
      ejecutarAccion(app, u.accion, {
        doc: fila, linea: lineas[0], etiquetasLinea: aplanar(etiquetasLineas, lineas[0]),
        despues: n, titulo: u.texto, textoGuardar: u.texto, iconoGuardar: a.icono, tonoGuardar: a.tono, nota: u.nota, alTerminar: recargar,
      });
      return undefined;
    }
    const p = ejecutarAccion(app, n, { doc: fila, alTerminar: recargar });
    // Solo las acciones directas (sin diálogo) dejan el botón "Procesando…".
    return !a.campos && !a.especial && !a.confirmar ? p : undefined;
  };

  return (
    <>
      <Cabecera
        modulo={mod}
        titulo={`${mayus(info.s)} ${nombre}`}
        descripcion={info.d}
        estado={ce ? <Estado codigo={fila[ce]} /> : null}
        acciones={
          <>
            {volver}
            {t === 'log_auditoria' && <Boton texto="Imprimir" icono="printer" alClic={() => window.print()} />}
          </>
        }
      />
      <section className="tarjeta" aria-label="Datos del registro">
        {(procesos.length > 0 || editar || borrable) && (
          <div className="barra-proceso" role="toolbar" aria-label="Acciones del registro">
            {/* Estado del documento y, debajo, por qué un botón está desactivado: todo con el mismo espaciado. */}
            <div className="barra-proceso__info">
              <p className="barra-proceso__texto"><Icono nombre="info" />{textoEstado(t, fila)}</p>
              {procesos.map(([n, a]) => {
                const motivo = motivoDe(a);
                return motivo ? (
                  <p key={'m-' + n} id={'motivo-' + n} className="barra-proceso__motivo">
                    <Icono nombre="circle-alert" /><span><strong>{unaLinea(a)?.texto || a.texto}:</strong> {motivo}</span>
                  </p>
                ) : null;
              })}
            </div>
            <div className="barra-proceso__botones">
              {editar && <Boton texto="Editar" icono="pencil" alClic={() => { abrirRegistro(app, t, { fila, etiquetas, alGuardar: recargar }); }} />}
              {procesos.map(([n, a]) => {
                const motivo = motivoDe(a);
                return (
                  <Boton
                    key={n} texto={unaLinea(a)?.texto || a.texto} icono={a.icono} tono={a.tono} alClic={() => ejecutar(n)}
                    deshabilitado={Boolean(motivo)} aria-describedby={motivo ? 'motivo-' + n : undefined}
                  />
                );
              })}
              {borrable && (
                <Boton
                  texto={m.d === 'fis' ? 'Eliminar' : 'Inactivar'}
                  icono={m.d === 'fis' ? 'trash-2' : 'ban'}
                  tono="peligro"
                  alClic={() => { borrarRegistro(app, t, fila, () => (m.d === 'fis' ? app.ir(rutaLista(t)) : recargar())); }}
                />
              )}
            </div>
          </div>
        )}
        <div className="tarjeta__cuerpo">
          <Ficha app={app} tabla={t} fila={fila} etiquetas={etiquetas} />
        </div>
      </section>

      {t === 'log_auditoria' && <Diferencias log={fila} />}
      {t === 'roles' && app.puedeEscribir('rolesxpermisos') && <MatrizPermisos key={'matriz-' + version} app={app} rol={fila} recargar={recargar} />}

      {(info.detalle || [])
        .filter((det) => app.puedeVer(det.t))
        .filter((det) => !det.si || fila[det.si]) // ej. ingredientes solo en las sub-recetas
        .filter((det) => !det.no || !fila[det.no]) // ej. las sub-recetas no se compran: sin proveedores
        .filter((det) => !(t === 'roles' && det.t === 'rolesxpermisos' && app.puedeEscribir('rolesxpermisos'))) // ya está en la matriz
        .map((det) => <SeccionHija key={'hija-' + det.t + '-' + version} app={app} padre={t} filaPadre={fila} det={det} recargar={recargar} />)}

      {t !== 'log_auditoria' && app.puedeVer('log_auditoria') && <Historial key={'historial-' + version} app={app} t={t} fila={fila} />}
    </>
  );
}

/* ---------- Líneas del documento / registros relacionados ---------- */
function SeccionHija({ app, padre, filaPadre, det, recargar }) {
  const h = det.t;
  const enlace = det.enlace || enlaceHijo(padre, h); // det.enlace: [[columna hija, columna padre]] si hay dos FK al padre
  const filtros = Object.fromEntries(enlace.map(([hc, pc]) => [hc, filaPadre[pc]]));
  const columnas = (DF.tablas[h].lista || []).filter((c) => !(c in filtros) && DF.columna(h, c));
  const [r, setR] = useState(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let vivo = true;
    DF.api.listar(h, { filtros, limite: 100 })
      .then((x) => vivo && setR(x))
      .catch((e) => vivo && setError(app.error(e, 'listar ' + h)));
    return () => { vivo = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  // Agregar línea: proceso del documento o formulario genérico con el padre fijo.
  const accionLinea = accionesDe(app, padre, filaPadre, (a) => a.linea === h);
  let agregarGenerico = false;
  if (!det.consulta && !accionLinea.length && meta(h).c && app.puedeEscribir(h) && enlace.length) {
    const condPadre = meta(padre).cond;
    agregarGenerico = !condPadre || condPadre.val.includes(filaPadre[condPadre.col]);
  }
  // soloSiVarias: con una sola línea lo hace el botón del documento (ej. "Recibir y confirmar").
  const porLinea = (fila) => accionesDe(app, padre, filaPadre, (a) => a.porLinea === h && !(a.soloSiVarias && r?.filas.length === 1)).map(([n, a]) => (
    <Boton
      key={n} texto={a.texto} icono={a.icono} chico
      alClic={() => { ejecutarAccion(app, n, { doc: filaPadre, linea: fila, etiquetasLinea: aplanar(r.etiquetas, fila), alTerminar: recargar }); }}
    />
  ));

  return (
    <section className="tarjeta" aria-labelledby={'sec-' + h}>
      <div className="tarjeta__titulo">
        <h2 id={'sec-' + h}><Icono nombre="list" />{det.titulo}</h2>
        <div className="cabecera__acciones">
          {accionLinea.map(([n, a]) => (
            <Boton key={n} texto={a.texto} icono={a.icono} tono="primario" chico alClic={() => { ejecutarAccion(app, n, { doc: filaPadre, alTerminar: recargar }); }} />
          ))}
          {agregarGenerico && (
            <Boton
              texto={`Agregar ${DF.tablas[h].s}`} icono="plus" tono="primario" chico
              alClic={() => {
                const textos = Object.fromEntries(enlace.map(([hc]) => [hc, nombreRegistro(padre, filaPadre)]));
                abrirRegistro(app, h, { fijos: filtros, textosFijos: textos, alGuardar: recargar });
              }}
            />
          )}
        </div>
      </div>
      <div className="tabla-envoltura">
        {error && <Vacio texto={error} icono="circle-alert" />}
        {!error && !r && <div className="tarjeta__cuerpo"><div className="esqueleto" /></div>}
        {r && !r.filas.length && <Vacio texto="Todavía no hay registros aquí." icono="list" />}
        {r && r.filas.length > 0 && (
          <>
            <table className="datos">
              <caption className="sr-only">{det.titulo}</caption>
              <thead>
                <tr>
                  {columnas.map((c) => <th key={c} scope="col" className={esNumerico(h, c) ? 'num' : undefined}>{DF.etiqueta(c)}</th>)}
                  <th scope="col" className="acciones"><span className="sr-only">Acciones</span></th>
                </tr>
              </thead>
              <tbody>
                {r.filas.map((fila) => (
                  <FilaTabla
                    key={meta(h).pk.map((c) => fila[c]).join('|')}
                    app={app} t={h} fila={fila} columnas={columnas} etiquetas={r.etiquetas} recargar={recargar} porLinea={porLinea} filaPadre={filaPadre} tPadre={padre}
                  />
                ))}
              </tbody>
            </table>
            {r.total > r.filas.length && (
              <p className="resumen-lista">Se muestran {r.filas.length} de {r.total}. <Link to={rutaLista(h)}>Ver todos</Link></p>
            )}
            {padre === 'facturas' && h === 'proxfac' && (
              <Totales filas={[['Subtotal', filaPadre.fac_subtotal], ['Descuento', Number(filaPadre.fac_descuento) > 0 ? -Number(filaPadre.fac_descuento) : 0], ['IVA', filaPadre.fac_iva], ['Total', filaPadre.fac_total, true]]} />
            )}
            {padre === 'compras' && h === 'insxoc' && (
              <Totales filas={[['Subtotal', filaPadre.oc_subtotal], ['IVA', filaPadre.oc_iva], ['Total', filaPadre.oc_total, true]]} />
            )}
            {padre === 'asientos' && h === 'ctaxasi' && (
              <Totales filas={[['Total debe', filaPadre.asi_total_debe], ['Total haber', filaPadre.asi_total_haber], ['Diferencia', Number(filaPadre.asi_total_debe) - Number(filaPadre.asi_total_haber), true]]} />
            )}
          </>
        )}
      </div>
    </section>
  );
}

/* ---------- Historial de auditoría (se carga al pedirlo) ---------- */
function Historial({ app, t, fila }) {
  const [eventos, setEventos] = useState(null); // {lista, etiquetas}
  const idSec = 'hist-' + t;

  async function buscar() {
    try {
      const claves = meta(t).pk.map((c) => String(fila[c]).trim());
      const r = await DF.api.listar('log_auditoria', { filtros: { log_tablaafectada: t.toUpperCase() }, limite: 100 });
      const propios = r.filas.filter((l) => {
        const v = l.log_valornuevo || l.log_valoranterior || {};
        return meta(t).pk.every((c, i) => String(v[c] ?? '').trim() === claves[i]);
      });
      setEventos({ lista: propios, etiquetas: r.etiquetas });
    } catch (e) {
      app.error(e, 'historial');
    }
  }

  return (
    <section className="tarjeta" aria-labelledby={idSec}>
      <div className="tarjeta__titulo">
        <h2 id={idSec}><Icono nombre="history" />Historial</h2>
        {!eventos && <Boton texto="Ver historial de cambios" icono="history" chico textoOcupado="Buscando…" alClic={buscar} />}
      </div>
      {eventos && (eventos.lista.length ? (
        <ul className="lista-simple">
          {eventos.lista.map((l) => (
            <li key={l.id_log}>
              <span>
                <Link to={rutaFicha('log_auditoria', l.id_log)}>{textoLista('log_accion', l.log_accion)}</Link>{' '}
                <span className="secundario">por {eventos.etiquetas.id_usuario?.[String(l.id_usuario ?? '').trim()] || 'sistema'}</span>
              </span>
              <span className="secundario">{DF.fechaHora(l.log_fechahora)}</span>
            </li>
          ))}
        </ul>
      ) : <Vacio texto="No hay eventos recientes de este registro en la bitácora." icono="history" />)}
    </section>
  );
}
