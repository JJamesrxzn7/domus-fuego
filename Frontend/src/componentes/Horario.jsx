import { horarioAgrupado } from '../nucleo/utilidades.js';
import Icono from './Icono.jsx';

/** Lista del horario agrupado por días (sale de nucleo/config.js). */
export default function Horario() {
  return (
    <ul className="lista-horario">
      {horarioAgrupado().map((h) => (
        <li key={h.dias}>
          <Icono nombre="clock" />
          <span><strong>{h.dias}:</strong> {h.horas}</span>
        </li>
      ))}
    </ul>
  );
}
