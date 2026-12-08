/* Una fila de un listado. La primera columna enlaza a la ficha (o abre la
   ficha en diálogo si la clave es compuesta). Acciones: ver, editar y
   eliminar/inactivar según el rol y el estado. En móvil cada celda muestra
   su título (data-titulo) y la fila se ve como tarjeta. */
import { Link } from 'react-router';
import DF from '../nucleo/index.js';
import Boton from './Boton.jsx';
import { Valor } from './Valores.jsx';
import { abrirRegistro, borrarRegistro, verEnDialogo } from '../formularios/acciones.jsx';
import { aplanar, esNumerico, meta, nombreRegistro, pkSimple, puedeBorrar, puedeEditar, rutaFicha } from '../logica/registros.js';

export default function FilaTabla({ app, t, fila, columnas, etiquetas, recargar, porLinea, filaPadre, tPadre }) {
  const simple = pkSimple(t);
  const nombre = nombreRegistro(t, fila);
  const ruta = simple ? rutaFicha(t, fila[meta(t).pk[0]]) : null;
  const ver = () => verEnDialogo(app, t, fila, etiquetas, recargar, filaPadre, tPadre);
  const fisico = meta(t).d === 'fis';

  return (
    <tr>
      {columnas.map((c, i) => {
        const valor = <Valor tabla={t} n={c} v={fila[c]} etiquetas={etiquetas} fila={fila} />;
        const clases = [esNumerico(t, c) ? 'num' : '', i === 0 ? 'celda-principal' : ''].filter(Boolean).join(' ') || undefined;
        return (
          <td key={c} data-titulo={DF.etiqueta(c)} className={clases}>
            {i !== 0 ? valor : simple
              ? <Link className="enlace-fila" to={ruta}>{valor}</Link>
              : <button type="button" className="enlace-fila boton-enlace" onClick={ver}>{valor}</button>}
          </td>
        );
      })}
      <td className="acciones" data-titulo="Acciones">
        {porLinea?.(fila)}
        {simple
          ? <Boton texto={`Ver ${nombre}`} icono="eye" soloIcono chico clase="boton--texto" a={ruta} />
          : <Boton texto={`Ver ${nombre}`} icono="eye" soloIcono chico clase="boton--texto" alClic={() => { ver(); }} />}
        {puedeEditar(app, t, fila, filaPadre, tPadre) && (
          <Boton
            texto={`Editar ${nombre}`} icono="pencil" soloIcono chico clase="boton--texto"
            alClic={() => { abrirRegistro(app, t, { fila, etiquetas: aplanar(etiquetas, fila), alGuardar: recargar }); }}
          />
        )}
        {puedeBorrar(app, t, fila, filaPadre, tPadre) && (
          <Boton
            texto={`${fisico ? 'Eliminar' : 'Inactivar'} ${nombre}`} icono={fisico ? 'trash-2' : 'ban'} soloIcono chico
            clase="boton--texto boton--peligro-texto"
            alClic={() => { borrarRegistro(app, t, fila, recargar); }}
          />
        )}
      </td>
    </tr>
  );
}
