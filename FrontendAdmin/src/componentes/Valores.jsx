/* =========================================================================
   Piezas pequeñas de presentación (antes ui.estado, ui.valor, ui.vacio,
   ui.esqueletoFilas y vistas.cabecera).
   ========================================================================= */
import DF from '../nucleo/index.js';
import Icono from './Icono.jsx';
import { textoValor } from '../logica/registros.js';
import { textoConUnidad, usaUnidad, useUnidades } from '../nucleo/unidades.js';

/** Chip de estado con color (ACT, APR, ANU…). */
export function Estado({ codigo }) {
  if (codigo === null || codigo === undefined) return '—';
  const c = String(codigo).trim();
  const [texto, tono] = DF.estados[c] || [c, 'neutro'];
  return <span className={'estado estado--' + tono}>{texto}</span>;
}

/** Valor formateado para tablas y fichas. Con `fila`, las cantidades y costos
    de insumos salen con su unidad ("40 g", "$24,00 / kg"). */
export function Valor({ tabla, n, v, etiquetas, fila }) {
  const unidades = useUnidades(Boolean(fila) && usaUnidad(n));
  if (v === null || v === undefined || v === '') return '—';
  if (fila && usaUnidad(n)) {
    const conUnidad = textoConUnidad(n, v, fila, unidades);
    if (conUnidad) return conUnidad;
  }
  if (/^estado_/.test(n)) return <Estado codigo={v} />;
  const col = DF.columna(tabla, n);
  if (col && col.tipo === 'bool' && !col.fk && !DF.valores[n]) {
    return (
      <span className="si-no">
        <Icono nombre={v ? 'circle-check' : 'circle-x'} />
        {v ? 'Sí' : 'No'}
      </span>
    );
  }
  return textoValor(tabla, n, v, etiquetas);
}

/** Bloque de estado vacío (sin datos, sin resultados, error). */
export function Vacio({ texto, icono, children }) {
  return (
    <div className="vacio-estado">
      <Icono nombre={icono || 'list'} />
      <p>{texto}</p>
      {children}
    </div>
  );
}

/** Filas "esqueleto" mientras carga una tabla. */
export function EsqueletoFilas({ columnas, filas = 5 }) {
  return (
    <tbody aria-hidden="true">
      {Array.from({ length: filas }, (_, i) => (
        <tr key={i}>
          {Array.from({ length: columnas }, (_, j) => (
            <td key={j}><div className="esqueleto" /></td>
          ))}
        </tr>
      ))}
    </tbody>
  );
}

/** Encabezado de cada página: módulo, título (h1 enfocable), estado, descripción y acciones. */
export function Cabecera({ modulo, titulo, descripcion, acciones, estado }) {
  return (
    <div className="cabecera">
      <div className="cabecera__texto">
        {modulo && (
          <p className="modulo-etiqueta"><Icono nombre={modulo.icono} />{modulo.nombre}</p>
        )}
        <div className="registro__resumen">
          <h1 tabIndex={-1} id="titulo-vista">{titulo}</h1>
          {estado}
        </div>
        {descripcion && <p>{descripcion}</p>}
      </div>
      {acciones && <div className="cabecera__acciones">{acciones}</div>}
    </div>
  );
}

/** Totales de un documento (factura, compra, asiento). */
export function Totales({ filas }) {
  return (
    <div className="tarjeta__cuerpo">
      <div className="totales">
        {filas.map(([t, v, fuerte]) => (
          <div key={t} className={fuerte ? 'total' : undefined}>
            <span>{t}</span>
            <span>{DF.moneda(v)}</span>
          </div>
        ))}
      </div>
    </div>
  );
}
