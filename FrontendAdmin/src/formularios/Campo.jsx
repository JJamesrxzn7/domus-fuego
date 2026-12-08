/* =========================================================================
   Campo de formulario controlado. Recibe el campo ya preparado (p), su
   valor crudo y su error, y avisa los cambios al formulario:
     alCambiar(crudo, validarYa)  ·  alSalir()
   Accesibilidad (igual que la versión HTML): etiqueta asociada, marca de
   obligatorio, ayuda y error enlazados con aria-describedby, aria-invalid,
   grupos de opciones con fieldset/legend y radiogroup.
   ========================================================================= */
import { useEffect, useId, useState } from 'react';
import Boton from '../componentes/Boton.jsx';
import { useAvisos } from '../contexto/Avisos.jsx';
import { generarClave, opcionesFk, todas } from '../logica/registros.js';
import { filtrarNumero } from './campos.js';

function Marca({ obligatorio }) {
  return obligatorio
    ? <span className="requerido" aria-hidden="true">*</span>
    : <span className="opcional">(opcional)</span>;
}

/** Opciones de una clave foránea (se cargan una vez y se guardan en caché).
    Con p.soloDe = { t, col, filtros } se dejan solo las que aparecen en esa
    tabla (ej. los insumos que ofrece el proveedor de la orden). */
function useOpcionesFk(p, alError, segun) {
  const [estado, setEstado] = useState({ lista: null, error: false });
  const tabla = p.vista === 'select' && !p.opciones ? p.col.fk.t : null;
  const filtro = JSON.stringify(p.filtro);
  const soloDe = JSON.stringify(p.soloDe || null);
  const claveSegun = segun ? 'segun:' + segun.clave : null;
  useEffect(() => {
    if (!tabla) return undefined;
    let vivo = true;
    const s = JSON.parse(soloDe);
    // Lista que depende de otro campo (ej. las unidades del insumo elegido).
    if (segun) setEstado({ lista: null, error: false });
    Promise.all([segun ? segun.cargar() : opcionesFk(tabla, JSON.parse(filtro)), s ? todas(s.t, s.filtros) : null])
      .then(([lista, permitidas]) => {
        if (!vivo) return;
        if (permitidas) {
          const ids = new Set(permitidas.filas.map((f) => String(f[s.col]).trim()));
          lista = lista.filter((o) => ids.has(String(o.v).trim()));
        }
        setEstado({ lista, error: false });
      })
      .catch((e) => {
        if (!vivo) return;
        setEstado({ lista: [], error: true });
        alError?.(e);
      });
    return () => { vivo = false; };
  }, [tabla, filtro, soloDe, claveSegun]); // eslint-disable-line react-hooks/exhaustive-deps
  return estado;
}

/** Ajuste que depende de otros campos ({ decimales, ayuda }); se recarga al cambiar su clave. */
function useAjuste(ajuste) {
  const [r, setR] = useState(null);
  const clave = ajuste ? ajuste.clave : null;
  useEffect(() => {
    if (!ajuste) return undefined;
    let vivo = true;
    ajuste.cargar().then((x) => vivo && setR(x || {})).catch(() => vivo && setR({}));
    return () => { vivo = false; };
  }, [clave]); // eslint-disable-line react-hooks/exhaustive-deps
  return ajuste ? r : null;
}

export default function Campo({ p: pBase, valor, error, alCambiar, alSalir, alError, contenedor, segun, ajuste }) {
  const aj = useAjuste(ajuste);
  const p = aj
    ? { ...pBase, ayuda: aj.ayuda ?? pBase.ayuda, numero: pBase.numero && aj.decimales !== undefined ? { ...pBase.numero, decimales: aj.decimales } : pBase.numero }
    : pBase;
  // Si la unidad pasa a no admitir decimales (ej. de kilos a cajas), se recorta lo escrito.
  useEffect(() => {
    if (!p.numero || !valor) return;
    const f = filtrarNumero(p, valor);
    if (f !== valor) alCambiar(f, false);
  }, [aj?.decimales]); // eslint-disable-line react-hooks/exhaustive-deps
  const base = useId();
  const id = base + '-' + p.n;
  const idAyuda = id + '-ayuda';
  const idError = id + '-error';
  const describe = [p.ayuda ? idAyuda : null, idError].join(' ').trim();
  const invalido = error ? 'true' : undefined;
  const { anunciar } = useAvisos();
  const fk = useOpcionesFk(p, alError, segun);
  // Si la lista depende de otro campo y el valor elegido ya no está en ella, se limpia.
  useEffect(() => {
    if (segun && fk.lista && valor && !fk.lista.some((o) => String(o.v).trim() === String(valor).trim())) alCambiar('', false);
  }, [fk.lista]); // eslint-disable-line react-hooks/exhaustive-deps
  const [verClave, setVerClave] = useState(false);
  const ancho = p.def.ancho ? ' ancho-completo' : '';

  const ayudaNodo = p.ayuda ? <p className="campo__ayuda" id={idAyuda}>{p.ayuda}</p> : null;
  const errorNodo = <p className="error-campo" id={idError} hidden={!error}>{error || ''}</p>;

  /* ---------- Solo lectura ---------- */
  if (p.vista === 'lectura') {
    const texto = p.def.textoValor ?? (p.def.valor === null || p.def.valor === undefined ? '—' : String(p.def.valor));
    return (
      <div className={'campo' + ancho} ref={contenedor}>
        <span className="etiqueta-lectura" id={id + '-l'}>{p.etiqueta}</span>
        <div className="solo-lectura-valor" aria-labelledby={id + '-l'} role="textbox" aria-readonly="true">{texto}</div>
      </div>
    );
  }

  /* ---------- Botones de opción (pocas opciones) ---------- */
  if (p.vista === 'radios') {
    return (
      <fieldset
        className={'campo' + (p.def.ancho !== false ? ' ancho-completo' : '')}
        style={{ border: 0, padding: 0 }}
        aria-describedby={describe}
        ref={contenedor}
      >
        <legend id={id + '-lg'}>{p.etiqueta} <Marca obligatorio={p.obligatorio || p.def?.marcado} /></legend>
        <div className="segmentado" role="radiogroup" aria-labelledby={id + '-lg'} aria-invalid={invalido}>
          {p.opciones.map((o) => (
            <label key={o.v}>
              <input
                type="radio"
                name={id + '-g'}
                value={o.v}
                checked={valor === String(o.v)}
                onChange={() => alCambiar(String(o.v), true)}
              />
              <span>{o.t}</span>
            </label>
          ))}
        </div>
        {ayudaNodo}
        {errorNodo}
      </fieldset>
    );
  }

  /* ---------- Interruptor (booleano) ---------- */
  if (p.vista === 'interruptor') {
    return (
      <div className={'campo' + ancho} ref={contenedor}>
        <label className="interruptor" htmlFor={id}>
          <input
            type="checkbox"
            id={id}
            role="switch"
            checked={Boolean(valor)}
            aria-describedby={describe}
            aria-invalid={invalido}
            onChange={(e) => alCambiar(e.target.checked, false)}
          />
          <span>{p.etiqueta}</span>
          <span className="interruptor__estado" aria-hidden="true">{valor ? 'Sí' : 'No'}</span>
        </label>
        {ayudaNodo}
        {errorNodo}
      </div>
    );
  }

  const etiqueta = (
    <label htmlFor={id}>
      {p.etiqueta} <Marca obligatorio={p.obligatorio || p.def?.marcado} />
    </label>
  );

  /* ---------- Lista desplegable (clave foránea o lista larga) ---------- */
  if (p.vista === 'select') {
    const lista = p.opciones || fk.lista;
    const cargando = !lista;
    let vacio = p.obligatorio ? 'Elige una opción…' : '— Ninguno —';
    if (cargando) vacio = 'Cargando opciones…';
    else if (fk.error) vacio = 'No se pudieron cargar las opciones';
    else if (segun?.vacio) vacio = segun.vacio;
    else if (p.soloDe && !lista.length) vacio = 'Este proveedor aún no tiene insumos registrados';
    else if (p.obligatorio && !lista.length) vacio = 'No hay opciones disponibles';
    // Si el valor actual no está entre las opciones (p. ej. un registro inactivo), se agrega.
    const faltante = !segun && valor && lista && !lista.some((o) => String(o.v) === valor);
    return (
      <div className={'campo' + ancho} ref={contenedor}>
        {etiqueta}
        <select
          id={id}
          name={p.n}
          required={p.obligatorio || undefined}
          disabled={cargando}
          value={cargando ? '' : valor}
          aria-describedby={describe}
          aria-invalid={invalido}
          onChange={(e) => alCambiar(e.target.value, true)}
        >
          <option value="">{vacio}</option>
          {(lista || []).map((o) => <option key={o.v} value={o.v}>{o.t}</option>)}
          {faltante && <option value={valor}>{p.def.textoValor || valor}</option>}
        </select>
        {ayudaNodo}
        {errorNodo}
      </div>
    );
  }

  /* ---------- Clave (con mostrar y generar) ---------- */
  if (p.vista === 'clave') {
    const generar = () => {
      const nueva = generarClave();
      setVerClave(true);
      alCambiar(nueva, true);
      anunciar('Clave generada: ' + nueva.split('').join(' '));
    };
    return (
      <div className={'campo' + ancho} ref={contenedor}>
        {etiqueta}
        <div className="clave-envoltura">
          <input
            id={id}
            name={p.n}
            type={verClave ? 'text' : 'password'}
            autoComplete={p.def.autocompletar || 'new-password'}
            maxLength={72}
            spellCheck="false"
            value={valor}
            aria-describedby={describe}
            aria-invalid={invalido}
            onChange={(e) => alCambiar(e.target.value, false)}
            onBlur={() => valor && alSalir()}
          />
          <Boton
            texto={verClave ? 'Ocultar clave' : 'Mostrar clave'}
            icono={verClave ? 'eye-off' : 'eye'}
            soloIcono
            clase="boton--texto"
            aria-pressed={verClave}
            alClic={() => setVerClave((v) => !v)}
          />
        </div>
        {p.def.generar && <div><Boton texto="Generar" icono="refresh-cw" chico alClic={generar} /></div>}
        {ayudaNodo}
        {errorNodo}
      </div>
    );
  }

  /* ---------- Texto, números, fechas ---------- */
  const propsEntrada = {
    id,
    name: p.n,
    autoComplete: 'off',
    spellCheck: p.control === 'textolargo' ? 'true' : 'false',
    value: valor,
    'aria-describedby': describe,
    'aria-invalid': invalido,
    onChange: (e) => alCambiar(p.numero ? filtrarNumero(p, e.target.value) : e.target.value, false),
    onBlur: () => alSalir(),
    ...p.atributos,
  };
  const largo = String(valor ?? '').length;
  return (
    <div className={'campo' + (p.control === 'textolargo' ? ' ancho-completo' : ancho)} ref={contenedor}>
      {etiqueta}
      {p.control === 'textolargo' ? <textarea rows={3} {...propsEntrada} /> : <input {...propsEntrada} />}
      <div className="campo__pie">
        {ayudaNodo}
        {p.contador && (
          <span className={'contador' + (largo >= p.atributos.maxLength ? ' contador--limite' : '')} aria-hidden="true">
            {largo}/{p.atributos.maxLength}
          </span>
        )}
      </div>
      {errorNodo}
    </div>
  );
}

/** Enfoca el control de un campo (en grupos de opciones, la opción marcada). */
export function enfocarEn(nodo) {
  if (!nodo) return;
  (nodo.querySelector('input[type=radio]:checked') || nodo.querySelector('input, select, textarea'))?.focus();
}
