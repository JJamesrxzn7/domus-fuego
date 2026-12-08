/* =========================================================================
   Crear cuenta (#/crear-cuenta). Solo con la API real.
   Quién puede registrarse: una persona que ya es EMPLEADO activo; se
   identifica con su cédula. La API decide:
   - si el empleado ya tenía usuario sin clave (p. ej. `admin` recién
     instalado), activa esa cuenta con la clave elegida y conserva sus roles;
   - si no tenía usuario, crea uno SIN ROLES: el administrador le asigna
     después un rol en Seguridad → Usuarios.
   Validación igual que en la API: errores junto a cada campo y en un
   resumen enlazado; el foco va al primer error.
   ========================================================================= */
import { useEffect, useRef, useState } from 'react';
import { Link, useNavigate } from 'react-router';
import DF from '../nucleo/index.js';
import Icono from '../componentes/Icono.jsx';
import MarcoIngreso from '../componentes/MarcoIngreso.jsx';

const CAMPOS = [
  { n: 'cedula', etiqueta: 'Cédula', tipo: 'text', max: 20, auto: 'off', modo: 'numeric', ayuda: 'La misma con la que Talento humano te registró como empleado.' },
  { n: 'usuario', etiqueta: 'Usuario', tipo: 'text', max: 50, auto: 'username', ayuda: 'De 3 a 50 caracteres: minúsculas, números, punto o guion. Ejemplo: maria.perez. Si el administrador ya te creó la cuenta, usa el usuario que te asignó.' },
  { n: 'clave', etiqueta: 'Clave', tipo: 'password', max: 72, auto: 'new-password', ayuda: 'Al menos 8 caracteres, con mayúsculas, minúsculas y números.' },
  { n: 'confirmar', etiqueta: 'Repite la clave', tipo: 'password', max: 72, auto: 'new-password' },
];

function validar(v) {
  const e = {};
  const cedula = v.cedula.trim();
  if (!cedula) e.cedula = 'Escribe tu cédula.';
  else if (!/^[0-9A-Za-z-]{5,20}$/.test(cedula)) e.cedula = 'Revisa la cédula: solo números (o letras y guion si es pasaporte).';
  const u = v.usuario.trim().toLowerCase();
  if (!u) e.usuario = 'Elige un nombre de usuario.';
  else if (!/^[a-z0-9._-]{3,50}$/.test(u)) e.usuario = 'De 3 a 50 caracteres: minúsculas, números, punto o guion.';
  if (!v.clave) e.clave = 'Elige una clave.';
  else if (v.clave.length < 8) e.clave = 'La clave debe tener al menos 8 caracteres.';
  else if (!/[a-z]/.test(v.clave) || !/[A-Z]/.test(v.clave) || !/\d/.test(v.clave)) e.clave = 'Combina mayúsculas, minúsculas y números.';
  if (!v.confirmar) e.confirmar = 'Repite la clave.';
  else if (v.clave && v.confirmar !== v.clave) e.confirmar = 'Las dos claves no coinciden.';
  return e;
}

export default function CrearCuenta() {
  const navegar = useNavigate();
  const [valores, setValores] = useState({ cedula: '', usuario: '', clave: '', confirmar: '' });
  const [errores, setErrores] = useState({});
  const [mensaje, setMensaje] = useState(null);
  const [verClave, setVerClave] = useState({ clave: false, confirmar: false });
  const [enviando, setEnviando] = useState(false);
  const [listo, setListo] = useState(null);
  const refs = { cedula: useRef(null), usuario: useRef(null), clave: useRef(null), confirmar: useRef(null) };
  const resumen = useRef(null);
  const titulo = useRef(null);

  useEffect(() => {
    document.title = 'Crear cuenta · Domus Fuego ERP';
    // Solo existe con la API real: en modo demostración se vuelve al ingreso.
    if (typeof DF.api.registrar !== 'function') navegar('/ingresar', { replace: true });
    else refs.cedula.current?.focus();
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => { if (listo) titulo.current?.focus(); }, [listo]);

  const poner = (n, v) => {
    setValores((x) => ({ ...x, [n]: v }));
    setErrores((x) => ({ ...x, [n]: null }));
  };

  function mostrarErrores(e) {
    setErrores(e);
    const primero = CAMPOS.find((c) => e[c.n]);
    if (Object.values(e).filter(Boolean).length > 1) requestAnimationFrame(() => resumen.current?.focus());
    else if (primero) refs[primero.n].current?.focus();
  }

  async function enviar(ev) {
    ev.preventDefault();
    setMensaje(null);
    const e = validar(valores);
    if (Object.keys(e).length) return mostrarErrores(e);

    setEnviando(true);
    try {
      const r = await DF.api.registrar({ cedula: valores.cedula, usuario: valores.usuario, clave: valores.clave });
      setValores({ cedula: '', usuario: '', clave: '', confirmar: '' });
      setListo(r);
    } catch (er) {
      if (er.errores && Object.keys(er.errores).length) {
        const e2 = {};
        for (const [campo, msj] of Object.entries(er.errores)) if (refs[campo]) e2[campo] = msj;
        if (Object.keys(e2).length) {
          setMensaje([er.message, 'error']);
          return mostrarErrores(e2);
        }
      }
      setMensaje([er instanceof DF.ErrorApi ? er.message : 'No se pudo conectar. Revisa tu conexión e intenta de nuevo.', 'error']);
      if (er.pista && refs[er.pista]) refs[er.pista].current?.focus();
    } finally {
      setEnviando(false);
    }
  }

  if (listo) {
    const ir = `/ingresar?usuario=${encodeURIComponent(listo.usuario)}`;
    return (
      <MarcoIngreso>
        <h1 ref={titulo} tabIndex={-1}>{listo.activada ? 'Cuenta activada' : 'Cuenta creada'}</h1>
        <div className="alerta alerta--ok" role="status">
          <Icono nombre="circle-check" />
          <p>
            {`Listo, ${listo.nombre}. Tu usuario es `}<strong>{listo.usuario}</strong>.
          </p>
        </div>
        {!listo.activada && (
          <p className="campo__ayuda">
            Tu cuenta todavía no tiene permisos. Pide al administrador que te asigne un rol en Seguridad → Usuarios; mientras
            tanto podrás ingresar, pero no verás ningún módulo.
          </p>
        )}
        <p><Link className="boton boton--primario boton--bloque" to={ir} replace>Ir a ingresar</Link></p>
      </MarcoIngreso>
    );
  }

  const listaErrores = CAMPOS.filter((c) => errores[c.n]);
  return (
    <MarcoIngreso>
      <h1>Crear cuenta</h1>
      <p className="subtitulo">Para el personal de Domus Fuego. Necesitas estar registrado como empleado.</p>

      <div role="alert" aria-live="assertive">
        {mensaje && (
          <div className={'alerta alerta--' + mensaje[1]}>
            <Icono nombre="circle-alert" />
            <p>{mensaje[0]}</p>
          </div>
        )}
      </div>

      {listaErrores.length > 1 && (
        <div className="resumen-errores" ref={resumen} tabIndex={-1} aria-labelledby="resumen-titulo">
          <h2 id="resumen-titulo">Revisa {listaErrores.length} datos</h2>
          <ul>
            {listaErrores.map((c) => (
              <li key={c.n}>
                <a href={'#' + c.n} onClick={(e) => { e.preventDefault(); refs[c.n].current?.focus(); }}>{`${c.etiqueta}: ${errores[c.n]}`}</a>
              </li>
            ))}
          </ul>
        </div>
      )}

      <form className="formulario" noValidate onSubmit={enviar}>
        {CAMPOS.map((c) => {
          const esClave = c.tipo === 'password';
          const describe = [c.ayuda && `${c.n}-ayuda`, `${c.n}-error`].filter(Boolean).join(' ');
          return (
            <div className="campo ancho-completo" key={c.n}>
              <label htmlFor={c.n}>{c.etiqueta} <span className="requerido" aria-hidden="true">*</span></label>
              {(() => {
                const entrada = (
                  <input
                    id={c.n} name={c.n} ref={refs[c.n]}
                    type={esClave && verClave[c.n] ? 'text' : c.tipo}
                    autoComplete={c.auto} inputMode={c.modo} autoCapitalize="none" spellCheck="false"
                    maxLength={c.max} required aria-describedby={describe} aria-invalid={errores[c.n] ? 'true' : undefined}
                    value={valores[c.n]}
                    onChange={(e) => poner(c.n, e.target.value)}
                  />
                );
                if (!esClave) return entrada;
                const visible = verClave[c.n];
                return (
                  <div className="clave-envoltura">
                    {entrada}
                    <button
                      type="button"
                      className="boton boton--texto boton--icono"
                      aria-controls={c.n}
                      aria-pressed={visible}
                      aria-label={visible ? `Ocultar ${c.etiqueta.toLowerCase()}` : `Mostrar ${c.etiqueta.toLowerCase()}`}
                      onClick={() => { setVerClave((v) => ({ ...v, [c.n]: !v[c.n] })); refs[c.n].current?.focus(); }}
                    >
                      <Icono nombre={visible ? 'eye-off' : 'eye'} />
                    </button>
                  </div>
                );
              })()}
              {c.ayuda && <p className="campo__ayuda" id={`${c.n}-ayuda`}>{c.ayuda}</p>}
              <p className="error-campo" id={`${c.n}-error`} hidden={!errores[c.n]}>{errores[c.n]}</p>
            </div>
          );
        })}
        <div className="ancho-completo">
          <button type="submit" className="boton boton--primario boton--bloque" disabled={enviando} aria-busy={enviando}>
            {enviando ? <><Icono nombre="loader-circle" clase="cargando" />Creando cuenta…</> : 'Crear cuenta'}
          </button>
        </div>
      </form>

      <p className="login__alterno">
        ¿Ya tienes cuenta? <Link to="/ingresar">Ingresar</Link>
      </p>
    </MarcoIngreso>
  );
}
