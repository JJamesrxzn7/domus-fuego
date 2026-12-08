/* =========================================================================
   Diálogo de formulario (antes form.dialogo).
   - Los valores viven en el estado de React (valor crudo por campo).
   - Valida al salir de cada campo y al guardar, con el error junto al
     campo y un resumen enlazado al inicio que recibe el foco.
   - Si hay cambios sin guardar, pregunta antes de cerrar.
   - Errores de la API: por campo cuando se puede, si no, alerta arriba.
   Props: titulo, descripcion, campos [def], textoGuardar, iconoGuardar,
          tonoGuardar, chico, ancho, validarExtra(datos) → {campo: msg},
          enviar(datos) → Promise, alExito(resultado), cerrar,
          alCambiar(n, crudo, poner)  (campos que dependen de otros),
          extra({errores, valores})   (contenido adicional en la grilla),
          obligatorio  (no se puede cerrar: solo guardar o "Salir del sistema")
   ========================================================================= */
import { useMemo, useRef, useState } from 'react';
import { AJUSTES_SEGUN, OPCIONES_SEGUN } from '../logica/registros.js';
import DF from '../nucleo/index.js';
import Boton from '../componentes/Boton.jsx';
import Dialogo from '../componentes/Dialogo.jsx';
import Icono from '../componentes/Icono.jsx';
import Campo, { enfocarEn } from './Campo.jsx';
import { crudoDe, leerCampo, prepararCampo, validarCampo } from './campos.js';
import { useApp } from '../contexto/Sesion.jsx';

export default function FormularioDialogo(op) {
  const app = useApp();
  const preparados = useMemo(() => op.campos.map(prepararCampo), []); // eslint-disable-line react-hooks/exhaustive-deps
  const [valores, setValores] = useState(() => Object.fromEntries(preparados.map((p) => [p.n, crudoDe(p, p.def.valor)])));
  const [errores, setErrores] = useState({});
  const [resumen, setResumen] = useState([]);
  const [alerta, setAlerta] = useState('');
  const [guardando, setGuardando] = useState(false);
  const sucio = useRef(false);
  const nodos = useRef({});
  const cajaResumen = useRef(null);
  const cuerpo = useRef(null);

  const porNombre = (n) => preparados.find((p) => p.n === n);
  const ponerError = (n, msg) => setErrores((e) => ({ ...e, [n]: msg }));

  /** Cambia el valor de un campo (y opcionalmente lo valida en el acto). */
  const cambiar = (n, crudo, validarYa) => {
    sucio.current = true;
    setValores((v) => ({ ...v, [n]: crudo }));
    if (validarYa || errores[n]) ponerError(n, validarCampo(porNombre(n), crudo));
    op.alCambiar?.(n, crudo, poner);
  };
  /** Permite a un campo cambiar a otro (p. ej. sugerir el usuario al elegir el empleado). */
  function poner(n, crudo, validar = true) {
    setValores((v) => ({ ...v, [n]: crudo }));
    if (validar) ponerError(n, validarCampo(porNombre(n), crudo));
  }
  const salir = (n) => {
    const crudo = valores[n];
    if ((crudo !== '' && crudo !== null && crudo !== undefined) || errores[n]) ponerError(n, validarCampo(porNombre(n), crudo));
  };

  function mostrarErrores(lista) {
    // También guarda errores de contenido extra (p. ej. "roles" en el nuevo usuario).
    setErrores({ ...Object.fromEntries(preparados.map((p) => [p.n, null])), ...lista });
    const items = Object.entries(lista).map(([n, msg]) => ({ n, msg, nombre: porNombre(n)?.etiqueta || DF.etiqueta(n) }));
    setResumen(items);
    if (items.length) setTimeout(() => cajaResumen.current?.focus(), 0);
  }

  const cancelar = async () => {
    if (!sucio.current) return op.cerrar();
    const si = await app.confirmar({
      titulo: '¿Descartar los cambios?', texto: 'Escribiste datos que aún no se guardaron.',
      aceptar: 'Descartar', cancelar: 'Seguir editando', tono: 'peligro',
    });
    if (si) op.cerrar();
  };

  async function enviar() {
    setAlerta('');
    const datos = {};
    const lista = {};
    for (const p of preparados) {
      datos[p.n] = leerCampo(p, valores[p.n]);
      if (p.vista === 'lectura') continue;
      const msg = validarCampo(p, valores[p.n]);
      if (msg) lista[p.n] = msg;
    }
    if (op.validarExtra) {
      for (const [k, msg] of Object.entries(op.validarExtra(datos) || {})) if (!lista[k]) lista[k] = msg;
    }
    if (Object.keys(lista).length) return mostrarErrores(lista);
    mostrarErrores({});
    setGuardando(true);
    try {
      const r = await op.enviar(datos);
      sucio.current = false;
      op.cerrar('ok');
      op.alExito?.(r);
    } catch (err) {
      setGuardando(false);
      if (err instanceof DF.ErrorApi && (err.pista === 'SESION' || err.pista === 'CAMBIO_CLAVE')) return app.error(err);
      const msg = err instanceof DF.ErrorApi ? err.message : 'Ocurrió un error inesperado. Intenta de nuevo.';
      if (!(err instanceof DF.ErrorApi)) console.error('[Domus ERP]', err);
      const editable = (n) => preparados.some((p) => p.n === n && p.vista !== 'lectura');
      const porCampo = err.errores || (err.pista && editable(err.pista) ? { [err.pista]: msg } : null);
      if (porCampo && Object.keys(porCampo).some((k) => porNombre(k))) mostrarErrores(porCampo);
      else {
        setAlerta(msg);
        if (cuerpo.current) cuerpo.current.closest('.dialogo__cuerpo').scrollTop = 0;
      }
    }
  }

  const botonCancelar = op.obligatorio
    ? <Boton texto="Salir del sistema" icono="log-out" alClic={() => app.salir()} />
    : <Boton texto="Cancelar" alClic={cancelar} deshabilitado={guardando} />;

  return (
    <Dialogo
      titulo={op.titulo}
      descripcion={op.descripcion}
      chico={op.chico}
      ancho={op.ancho}
      sinCerrar={op.obligatorio}
      alCancelar={op.obligatorio ? () => {} : cancelar}
      alEnviar={enviar}
      pie={
        <>
          {botonCancelar}
          <Boton
            tipo="submit"
            texto={op.textoGuardar || 'Guardar'}
            tono={op.tonoGuardar || 'primario'}
            icono={op.iconoGuardar || 'check'}
            ocupado={guardando}
            textoOcupado="Guardando…"
          />
        </>
      }
    >
      <div ref={cuerpo}>
        <div role="alert">
          {alerta && <div className="alerta alerta--error"><Icono nombre="circle-alert" /><p>{alerta}</p></div>}
        </div>
        <div className="resumen-errores" tabIndex={-1} hidden={!resumen.length} ref={cajaResumen}>
          {resumen.length > 0 && (
            <>
              <h3>{resumen.length === 1 ? 'Hay 1 dato por corregir' : `Hay ${resumen.length} datos por corregir`}</h3>
              <ul>
                {resumen.map((r) => (
                  <li key={r.n}>
                    <a href="#" onClick={(e) => { e.preventDefault(); enfocarEn(nodos.current[r.n]); }}>
                      {r.nombre}: {r.msg}
                    </a>
                  </li>
                ))}
              </ul>
            </>
          )}
        </div>
        {preparados.some((p) => p.vista !== 'lectura') && (
          <p className="campo__ayuda" style={{ marginBottom: '1rem' }}>
            Los campos marcados con <span className="requerido">*</span> son obligatorios.
          </p>
        )}
        <div className="formulario">
          {preparados.map((p) => (
            <Campo
              key={p.n}
              p={p}
              valor={valores[p.n]}
              error={errores[p.n]}
              segun={OPCIONES_SEGUN[`${p.def.tabla}.${p.n}`]?.(valores)}
              ajuste={AJUSTES_SEGUN[`${p.def.tabla}.${p.n}`]?.(valores)}
              alCambiar={(crudo, validarYa) => cambiar(p.n, crudo, validarYa)}
              alSalir={() => salir(p.n)}
              alError={(e) => app.error(e, 'opciones')}
              contenedor={(el) => { nodos.current[p.n] = el; }}
            />
          ))}
          {op.extra?.({ errores, valores, sucio: () => { sucio.current = true; }, limpiarError: (n) => ponerError(n, null) })}
        </div>
      </div>
    </Dialogo>
  );
}
