/* Auditoría: tabla "antes / después" de un evento de la bitácora, con la
   opción de mostrar solo los campos que cambiaron. */
import { useState } from 'react';
import DF from '../nucleo/index.js';
import Icono from '../componentes/Icono.jsx';
import { Vacio } from '../componentes/Valores.jsx';
import { textoValor } from '../logica/registros.js';

export default function Diferencias({ log }) {
  const antes = log.log_valoranterior || {};
  const despues = log.log_valornuevo || {};
  const tabla = String(log.log_tablaafectada || '').toLowerCase();
  const claves = [...new Set([...Object.keys(antes), ...Object.keys(despues)])];
  const cambiadas = claves.filter((k) => JSON.stringify(antes[k]) !== JSON.stringify(despues[k]));
  const esUpdate = String(log.log_accion || '').startsWith('UPDATE');
  const [soloCambios, setSoloCambios] = useState(esUpdate && cambiadas.length > 0);

  const fmt = (k, v) => {
    if (v === undefined) return '—';
    if (v !== null && typeof v === 'object') return JSON.stringify(v);
    return DF.columna(tabla, k) ? textoValor(tabla, k, v, null) : String(v ?? '—');
  };

  const titulo = (
    <div className="tarjeta__titulo">
      <h2 id="tit-dif"><Icono nombre="history" />Qué cambió</h2>
    </div>
  );
  if (!claves.length) {
    return (
      <section className="tarjeta" aria-labelledby="tit-dif">
        {titulo}
        <Vacio texto={['LOGIN', 'LOGOUT'].includes(log.log_accion) ? 'Evento de ingreso o salida: no modifica datos.' : 'Este evento no guarda valores.'} icono="info" />
      </section>
    );
  }

  const visibles = claves.filter((k) => !soloCambios || cambiadas.includes(k));
  return (
    <section className="tarjeta" aria-labelledby="tit-dif">
      {titulo}
      <div className="herramientas">
        <p style={{ margin: 0, flex: 1 }}>
          {log.log_accion === 'INSERT' ? 'Registro creado con estos datos.' : log.log_accion === 'DELETE' ? 'Datos del registro eliminado.' : `${cambiadas.length} campo(s) cambiaron.`}
        </p>
        {esUpdate && (
          <label className="interruptor" htmlFor="solo-cambios">
            <input type="checkbox" id="solo-cambios" role="switch" checked={soloCambios} onChange={(e) => setSoloCambios(e.target.checked)} />
            Mostrar solo lo que cambió
          </label>
        )}
      </div>
      <div className="tabla-envoltura">
        <table className="datos diferencias">
          <caption className="sr-only">Valores antes y después del cambio</caption>
          <thead>
            <tr><th scope="col">Campo</th><th scope="col">Antes</th><th scope="col">Después</th></tr>
          </thead>
          <tbody>
            {visibles.map((k) => {
              const cambio = cambiadas.includes(k) && esUpdate;
              return (
                <tr key={k} className={cambio ? 'cambio' : undefined}>
                  <th scope="row" data-titulo="Campo">
                    {DF.etiqueta(k)}
                    {cambio && <span className="sr-only"> (cambió)</span>}
                  </th>
                  <td data-titulo="Antes" className={cambio ? 'antes' : undefined}>{log.log_valoranterior ? fmt(k, antes[k]) : '—'}</td>
                  <td data-titulo="Después" className={cambio ? 'despues' : undefined}>{log.log_valornuevo ? fmt(k, despues[k]) : '—'}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </section>
  );
}
