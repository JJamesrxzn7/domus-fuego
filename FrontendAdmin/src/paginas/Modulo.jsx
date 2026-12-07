/* Resumen de un módulo: tarjetas con las secciones que el rol puede ver. */
import { Link, useParams } from 'react-router';
import DF from '../nucleo/index.js';
import Icono from '../componentes/Icono.jsx';
import { Cabecera } from '../componentes/Valores.jsx';
import { useApp } from '../contexto/Sesion.jsx';
import usePagina from '../ganchos/usePagina.js';
import { iconoTabla, rutaLista } from '../logica/registros.js';
import { NoEncontrada, SinPermiso } from './Avisos.jsx';

export default function Modulo() {
  const { modulo } = useParams();
  const app = useApp();
  const mod = DF.modulos.find((m) => m.id === modulo);
  if (!mod) return <NoEncontrada />;
  const tablas = mod.tablas.filter((t) => app.puedeVer(t));
  if (!tablas.length) return <SinPermiso />;
  return <Contenido mod={mod} tablas={tablas} />;
}

function Contenido({ mod, tablas }) {
  usePagina({ titulo: mod.nombre, migas: [{ t: mod.nombre }] });
  return (
    <>
      <Cabecera modulo={mod} titulo={mod.nombre} descripcion={`${tablas.length} secciones disponibles para tu rol.`} />
      <ul className="indicadores secciones">
        {tablas.map((t) => (
          <li key={t}>
            <Link className="tarjeta indicador seccion" to={rutaLista(t)}>
              <span className="indicador__icono"><Icono nombre={iconoTabla(t)} /></span>
              <span>
                <strong className="seccion__titulo">{DF.tablas[t].t}</strong>
                <span>{DF.tablas[t].d}</span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </>
  );
}
