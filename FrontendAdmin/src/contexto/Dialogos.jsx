/* =========================================================================
   Pila de diálogos. Permite abrir un diálogo desde cualquier parte (un
   botón de una fila, un proceso, el menú del usuario) con una llamada:
     const valor = await abrir((cerrar) => <MiDialogo cerrar={cerrar} />);
   y confirmar con:
     if (await confirmar({ titulo, texto, aceptar, tono: 'peligro' })) …
   La promesa se resuelve con el valor que se pasa a cerrar(valor).

   Los diálogos se dibujan donde esté <PilaDialogos />. Se coloca dentro
   de la sesión (Aplicacion.jsx) para que el contenido de los diálogos
   tenga acceso al contexto de la sesión (permisos, manejo de errores).
   ========================================================================= */
import { createContext, useCallback, useContext, useMemo, useRef, useState } from 'react';
import Boton from '../componentes/Boton.jsx';
import Dialogo from '../componentes/Dialogo.jsx';
import Icono from '../componentes/Icono.jsx';

const Contexto = createContext(null);
export const useDialogos = () => useContext(Contexto);

/** Confirmación: lo seguro ("Volver") recibe el foco primero (prevención de errores). */
function Confirmacion({ op, cerrar }) {
  const volver = useRef(null);
  const tono = op.tono === 'peligro' ? 'primario' : op.tono || 'primario';
  return (
    <Dialogo
      titulo={op.titulo}
      chico
      enfocar={volver}
      alCancelar={() => cerrar(false)}
      alEnviar={() => cerrar(true)}
      pie={
        <>
          <Boton ref={volver} texto={op.cancelar || 'Volver'} alClic={() => cerrar(false)} />
          <Boton tipo="submit" texto={op.aceptar || 'Aceptar'} tono={tono} icono={op.icono} />
        </>
      }
    >
      {op.tono === 'peligro' ? (
        <div className="alerta alerta--aviso"><Icono nombre="triangle-alert" /><p>{op.texto}</p></div>
      ) : (
        <p>{op.texto}</p>
      )}
      {op.detalle && <p className="campo__ayuda">{op.detalle}</p>}
    </Dialogo>
  );
}

export function DialogosProvider({ children }) {
  const [pila, setPila] = useState([]);
  const siguiente = useRef(0);

  const abrir = useCallback((dibujar) => new Promise((resolver) => {
    const id = ++siguiente.current;
    const cerrar = (valor) => {
      setPila((p) => p.filter((d) => d.id !== id));
      resolver(valor);
    };
    setPila((p) => [...p, { id, dibujar, cerrar }]);
  }), []);

  const confirmar = useCallback((op) => abrir((cerrar) => <Confirmacion op={op} cerrar={cerrar} />), [abrir]);

  /** Cierra todo (al cambiar de página): cada promesa se resuelve con undefined. */
  const actual = useRef(pila);
  actual.current = pila;
  const cerrarTodos = useCallback(() => {
    actual.current.forEach((d) => d.cerrar(undefined));
  }, []);

  const valor = useMemo(() => ({ abrir, confirmar, cerrarTodos, pila }), [abrir, confirmar, cerrarTodos, pila]);
  return <Contexto.Provider value={valor}>{children}</Contexto.Provider>;
}

/** Dibuja los diálogos abiertos, en orden (el último queda encima). */
export function PilaDialogos() {
  const { pila } = useDialogos();
  return pila.map((d) => <DialogoEnPila key={d.id} d={d} />);
}

function DialogoEnPila({ d }) {
  return d.dibujar(d.cerrar);
}
