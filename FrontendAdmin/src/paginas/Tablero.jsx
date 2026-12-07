/* =========================================================================
   Tablero de inicio: saludo, atajos para crear (según el rol),
   indicadores del día (los que requieren atención se resaltan),
   próximas reservas, actividad reciente y accesos a los módulos.
   ========================================================================= */
import { useEffect, useState } from 'react';
import { Link } from 'react-router';
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Icono from '../componentes/Icono.jsx';
import { Estado, Vacio } from '../componentes/Valores.jsx';
import { useApp } from '../contexto/Sesion.jsx';
import usePagina from '../ganchos/usePagina.js';
import { ejecutarAccion } from '../formularios/acciones.jsx';
import { mayus, nombreTabla, rutaFicha, rutaLista, textoLista, textoRol } from '../logica/registros.js';

// [clave, texto, ícono, tabla, estado para filtrar, formato, alerta si > 0]
const INDICADORES = [
  ['ventas_hoy', 'Ventas aprobadas hoy', 'receipt', 'facturas', 'APR', (v) => DF.moneda(v)],
  ['facturas_abiertas', 'Facturas abiertas', 'file-text', 'facturas', 'ABI'],
  ['comandas_pendientes', 'Comandas por despachar', 'chef-hat', 'comandas', 'PEN'],
  ['reservas_hoy', 'Reservas para hoy', 'calendar', 'reservas', ''],
  ['reservas_pendientes', 'Reservas por confirmar', 'calendar-check', 'reservas', 'PEN', null, true],
  ['insumos_bajo_minimo', 'Insumos bajo el mínimo', 'triangle-alert', 'insumos', '', null, true],
  ['lotes_por_caducar', 'Lotes que caducan en 3 días', 'clock', 'lotes_insumos', 'ACT', null, true],
  ['compras_abiertas', 'Órdenes de compra abiertas', 'truck', 'compras', 'ABI'],
  ['recepciones_pendientes', 'Recepciones pendientes', 'package-check', 'recepciones', 'PEN', null, true],
  ['asientos_error', 'Asientos con error', 'circle-alert', 'asientos', 'ERR', null, true],
  ['usuarios_bloqueados', 'Usuarios bloqueados', 'lock', 'usuarios', 'BLO', null, true],
];

export default function Tablero() {
  const app = useApp();
  const p = app.perfil;
  const [datos, setDatos] = useState(null);
  const [error, setError] = useState('');
  usePagina({ titulo: 'Inicio', migas: [] });

  useEffect(() => {
    let vivo = true;
    DF.api.tablero().then((v) => vivo && setDatos(v)).catch((e) => vivo && setError(app.error(e, 'tablero')));
    return () => { vivo = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  const hoy = new Intl.DateTimeFormat('es-EC', { timeZone: 'America/Guayaquil', weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(new Date());
  const h = Number(DF.ahora().hora.slice(0, 2));
  const saludo = h < 12 ? 'Buenos días' : h < 19 ? 'Buenas tardes' : 'Buenas noches';
  const atajos = Object.entries(DF.accionesUI).filter(([n, a]) => a.crea && app.puedeAccion(n)).slice(0, 3);
  const modulos = DF.modulos.filter((m) => m.tablas.some((t) => app.puedeVer(t)));

  return (
    <>
      <section className="saludo" aria-labelledby="titulo-vista">
        <div>
          <h1 id="titulo-vista" tabIndex={-1}>{saludo}, {p.nombre.split(' ')[0]}</h1>
          <p>{mayus(hoy)} · {p.roles.map(textoRol).join(', ')}</p>
        </div>
        {atajos.length > 0 && (
          <div className="cabecera__acciones">
            {atajos.map(([n, a]) => (
              <Boton
                key={n}
                texto={a.texto}
                icono={a.icono}
                tono="primario"
                alClic={() => { ejecutarAccion(app, n, { alTerminar: (r) => r?.id && app.ir(rutaFicha(a.tabla, r.id)) }); }}
              />
            ))}
          </div>
        )}
      </section>

      {error && <div className="tarjeta"><Vacio texto={error} icono="circle-alert" /></div>}
      {!error && !datos && (
        <div aria-busy="true">
          <ul className="indicadores">
            {[0, 1, 2, 3].map((i) => <li key={i} className="tarjeta indicador"><div className="esqueleto" style={{ width: '100%' }} /></li>)}
          </ul>
        </div>
      )}
      {datos && (
        <div>
          <ul className="indicadores" aria-label="Indicadores del día">
            {INDICADORES.filter(([k, , , tabla]) => datos[k] !== undefined && app.puedeVer(tabla)).map(([k, texto, icono, tabla, estado, fmt, alerta]) => {
              const enAlerta = alerta && Number(datos[k]) > 0;
              return (
                <li key={k}>
                  <Link className={'tarjeta indicador' + (enAlerta ? ' indicador--alerta' : '')} to={rutaLista(tabla) + (estado ? '?estado=' + estado : '')}>
                    <span className="indicador__icono"><Icono nombre={icono} /></span>
                    <span>
                      <strong>{fmt ? fmt(datos[k]) : String(datos[k])}</strong>
                      <span>{texto + (enAlerta ? ' · requiere atención' : '')}</span>
                    </span>
                  </Link>
                </li>
              );
            })}
          </ul>
          <div className="columnas">
            {datos.proximas_reservas && (
              <section className="tarjeta" aria-labelledby="tit-reservas">
                <div className="tarjeta__titulo">
                  <h2 id="tit-reservas"><Icono nombre="calendar" />Próximas reservas</h2>
                  <Boton texto="Ver todas" chico a={rutaLista('reservas')} />
                </div>
                {datos.proximas_reservas.length ? (
                  <ul className="lista-simple">
                    {datos.proximas_reservas.map((r) => (
                      <li key={r.id_reserva}>
                        <span>
                          <Link to={rutaFicha('reservas', r.id_reserva)}>{r.res_nombre_contacto}</Link><br />
                          <span className="secundario">{`${DF.fecha(r.res_fecha)} · ${DF.hora(r.res_hora)} · ${r.res_num_personas} personas`}</span>
                        </span>
                        <Estado codigo={r.estado_res} />
                      </li>
                    ))}
                  </ul>
                ) : <Vacio texto="No hay reservas próximas." icono="calendar" />}
              </section>
            )}
            {datos.ultimos_eventos && (
              <section className="tarjeta" aria-labelledby="tit-eventos">
                <div className="tarjeta__titulo">
                  <h2 id="tit-eventos"><Icono nombre="history" />Actividad reciente</h2>
                  <Boton texto="Auditoría" chico a={rutaLista('log_auditoria')} />
                </div>
                <ul className="lista-simple">
                  {datos.ultimos_eventos.map((l) => (
                    <li key={l.id_log}>
                      <span>
                        <Link to={rutaFicha('log_auditoria', l.id_log)}>{`${textoLista('log_accion', l.log_accion)} · ${nombreTabla(l.log_tablaafectada)}`}</Link><br />
                        <span className="secundario">{`${l.usr_username || 'sistema'} · ${DF.fechaHora(l.log_fechahora)}`}</span>
                      </span>
                    </li>
                  ))}
                </ul>
              </section>
            )}
            <section className="tarjeta" aria-labelledby="tit-modulos">
              <div className="tarjeta__titulo">
                <h2 id="tit-modulos"><Icono nombre="layout-dashboard" />Tus módulos</h2>
              </div>
              <div className="accesos">
                {modulos.map((m) => <Boton key={m.id} texto={m.nombre} icono={m.icono} a={'/' + m.id} />)}
              </div>
            </section>
          </div>
        </div>
      )}
    </>
  );
}
