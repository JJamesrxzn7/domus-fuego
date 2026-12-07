/* Ficha de detalle de un registro (lista de definiciones). Las claves
   foráneas enlazan a la ficha del registro relacionado si el rol puede verlo. */
import { Link } from 'react-router';
import DF from '../nucleo/index.js';
import { Valor } from './Valores.jsx';
import { meta, pkSimple, rutaFicha, textoValor } from '../logica/registros.js';

export default function Ficha({ app, tabla, fila, etiquetas, alNavegar }) {
  return (
    <dl className="ficha">
      {meta(tabla).columnas.filter((c) => c.tipo !== 'jsonb').map((col) => {
        const v = fila[col.n];
        const enlazar = col.fk && v && app.puedeVer(col.fk.t) && pkSimple(col.fk.t);
        return (
          <div key={col.n}>
            <dt>{DF.etiqueta(col.n)}</dt>
            <dd>
              {enlazar
                ? <Link to={rutaFicha(col.fk.t, v)} onClick={alNavegar}>{textoValor(tabla, col.n, v, etiquetas)}</Link>
                : <Valor tabla={tabla} n={col.n} v={v} etiquetas={etiquetas} fila={fila} />}
            </dd>
          </div>
        );
      })}
    </dl>
  );
}
