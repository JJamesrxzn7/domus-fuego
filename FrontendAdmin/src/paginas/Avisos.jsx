/* Páginas de aviso: dirección inexistente y sección sin permiso. */
import Boton from '../componentes/Boton.jsx';
import { Cabecera, Vacio } from '../componentes/Valores.jsx';
import usePagina from '../ganchos/usePagina.js';
import DF from '../nucleo/index.js';

export function NoEncontrada() {
  usePagina({ titulo: 'Página no encontrada', migas: [{ t: 'No encontrada' }] });
  return (
    <>
      <Cabecera titulo="No encontramos esa página" descripcion="La dirección no existe o cambió." />
      <div className="tarjeta">
        <Vacio texto="Revisa el enlace o vuelve al inicio." icono="circle-alert">
          <Boton texto="Ir al inicio" icono="layout-dashboard" a="/" tono="primario" />
        </Vacio>
      </div>
    </>
  );
}

export function SinPermiso({ modulo, tabla }) {
  usePagina({ titulo: 'Sin acceso', migas: [{ t: 'Sin acceso' }] });
  return (
    <>
      <Cabecera modulo={modulo} titulo={tabla ? DF.tablas[tabla].t : 'Sin acceso'} />
      <div className="tarjeta">
        <Vacio texto="Tu rol no tiene permiso para ver esta sección. Si lo necesitas, pídelo al administrador." icono="lock">
          <Boton texto="Ir al inicio" icono="layout-dashboard" a="/" tono="primario" />
        </Vacio>
      </div>
    </>
  );
}
