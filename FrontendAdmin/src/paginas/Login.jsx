/* =========================================================================
   Ingreso al sistema (antes login.html + login.js).
   - Valida antes de enviar; error junto al campo y foco en el primero.
   - Permite ver la clave y avisa si las mayúsculas están activas.
   - Muestra el motivo de llegada (sesión vencida, salida).
   - En modo demostración ofrece entrar con un perfil de cada rol.
   - Si ya hay una sesión válida, entra directo.
   - Con la API real ofrece "Crear cuenta" (paginas/CrearCuenta.jsx).
   ========================================================================= */
import { useEffect, useRef, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router';
import DF, { CONFIG } from '../nucleo/index.js';
import Icono from '../componentes/Icono.jsx';
import MarcoIngreso from '../componentes/MarcoIngreso.jsx';
import { DESTINO } from '../contexto/Sesion.jsx';

const MOTIVOS = {
  expirada: ['Tu sesión terminó por seguridad. Ingresa nuevamente para continuar donde estabas.', 'aviso'],
  salida: ['Cerraste tu sesión correctamente.', 'info'],
  inactividad: ['Tu sesión se cerró tras unos minutos sin actividad. Ingresa nuevamente para continuar donde estabas.', 'aviso'],
};

function Ocupado({ texto }) {
  return <><Icono nombre="loader-circle" clase="cargando" />{texto}</>;
}

export default function Login() {
  const navegar = useNavigate();
  const [params] = useSearchParams();
  // Al volver de "Crear cuenta" el usuario llega ya escrito (?usuario=...).
  const [usuario, setUsuario] = useState(() => (params.get('usuario') || '').slice(0, 50));
  const [clave, setClave] = useState('');
  const [errores, setErrores] = useState({});
  const [mensaje, setMensaje] = useState(() => MOTIVOS[params.get('motivo')] || null);
  const [verClave, setVerClave] = useState(false);
  const [mayus, setMayus] = useState(false);
  const [enviando, setEnviando] = useState(false);
  const [demoActivo, setDemoActivo] = useState(null);
  const campoUsuario = useRef(null);
  const campoClave = useRef(null);
  const hayDemo = CONFIG.modo === 'demo' && typeof DF.api.loginDemo === 'function';
  const hayRegistro = typeof DF.api.registrar === 'function';

  useEffect(() => {
    document.title = 'Ingresar · Domus Fuego ERP';
    (params.get('usuario') ? campoClave : campoUsuario).current?.focus();
    // Si ya hay una sesión válida, entra directo.
    let vivo = true;
    DF.api.sesion().then((p) => vivo && entrar(p)).catch(() => { /* sin sesión: se queda aquí */ });
    return () => { vivo = false; };
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  function entrar(perfil) {
    let destino = DF.almacen.leer('sessionStorage', DESTINO) || '';
    DF.almacen.borrar('sessionStorage', DESTINO);
    if (!/^\/[\w/-]*$/.test(destino)) destino = '/';
    setMensaje([`Bienvenido, ${perfil.nombre}. Abriendo el sistema…`, 'ok']);
    navegar(destino, { replace: true });
  }

  async function enviar(e) {
    e.preventDefault();
    setMensaje(null);
    const u = usuario.trim().toLowerCase();
    const err = {};
    if (!u) err.usuario = 'Escribe tu usuario.';
    else if (!/^[a-z0-9._-]{3,50}$/.test(u)) err.usuario = 'El usuario tiene de 3 a 50 caracteres: minúsculas, números, punto o guion.';
    if (!clave) err.clave = 'Escribe tu clave.';
    setErrores(err);
    if (err.usuario) return campoUsuario.current.focus();
    if (err.clave) return campoClave.current.focus();

    setEnviando(true);
    try {
      const r = await DF.api.login(u, clave);
      if (!r.ok) {
        const extra = r.intentos_restantes !== undefined && r.intentos_restantes <= 2
          ? ` Te quedan ${r.intentos_restantes} intento(s) antes de que se bloquee el usuario.` : '';
        setMensaje([r.mensaje + extra, 'error']);
        setClave('');
        campoClave.current.focus();
        return;
      }
      entrar(r.perfil);
    } catch (er) {
      setMensaje([er instanceof DF.ErrorApi ? er.message : 'No se pudo conectar. Revisa tu conexión e intenta de nuevo.', 'error']);
    } finally {
      setEnviando(false);
    }
  }

  async function entrarDemo(u) {
    setMensaje(null);
    setDemoActivo(u.usuario);
    try {
      const r = await DF.api.loginDemo(u.usuario);
      if (r.ok) entrar(r.perfil);
      else setMensaje([r.mensaje + ' (Puedes restablecer los datos de demostración desde el menú de tu usuario.)', 'error']);
    } catch (er) {
      setMensaje([er.message || 'No se pudo ingresar.', 'error']);
    } finally {
      setDemoActivo(null);
    }
  }

  return (
    <MarcoIngreso>
          <h1>Ingresar al sistema</h1>
          <p className="subtitulo">Ingresa con tu usuario y tu clave.</p>

          <div role="alert" aria-live="assertive">
            {mensaje && (
              <div className={'alerta alerta--' + mensaje[1]}>
                <Icono nombre={mensaje[1] === 'info' ? 'info' : 'circle-alert'} />
                <p>{mensaje[0]}</p>
              </div>
            )}
          </div>

          <form className="formulario" noValidate onSubmit={enviar}>
            <div className="campo ancho-completo">
              <label htmlFor="usuario">Usuario <span className="requerido" aria-hidden="true">*</span></label>
              <input
                id="usuario" name="usuario" type="text" autoComplete="username" autoCapitalize="none" spellCheck="false"
                maxLength={50} required aria-describedby="usuario-error" aria-invalid={errores.usuario ? 'true' : undefined}
                ref={campoUsuario} value={usuario}
                onChange={(e) => { setUsuario(e.target.value); setErrores((x) => ({ ...x, usuario: null })); }}
              />
              <p className="error-campo" id="usuario-error" hidden={!errores.usuario}>{errores.usuario}</p>
            </div>
            <div className="campo ancho-completo">
              <label htmlFor="clave">Clave <span className="requerido" aria-hidden="true">*</span></label>
              <div className="clave-envoltura">
                <input
                  id="clave" name="clave" type={verClave ? 'text' : 'password'} autoComplete="current-password" maxLength={72} required
                  aria-describedby="clave-error clave-mayus" aria-invalid={errores.clave ? 'true' : undefined}
                  ref={campoClave} value={clave}
                  onChange={(e) => { setClave(e.target.value); setErrores((x) => ({ ...x, clave: null })); }}
                  onKeyUp={(e) => setMayus(e.getModifierState?.('CapsLock') || false)}
                />
                <button
                  type="button"
                  className="boton boton--texto boton--icono ver-clave"
                  aria-controls="clave"
                  aria-pressed={verClave}
                  aria-label={verClave ? 'Ocultar clave' : 'Mostrar clave'}
                  onClick={() => { setVerClave((v) => !v); campoClave.current.focus(); }}
                >
                  <Icono nombre={verClave ? 'eye-off' : 'eye'} />
                </button>
              </div>
              <p className="campo__ayuda" id="clave-mayus" hidden={!mayus}>Tienes activadas las mayúsculas.</p>
              <p className="error-campo" id="clave-error" hidden={!errores.clave}>{errores.clave}</p>
            </div>
            <div className="ancho-completo">
              <button type="submit" className="boton boton--primario boton--bloque" disabled={enviando} aria-busy={enviando}>
                {enviando ? <Ocupado texto="Ingresando…" /> : 'Ingresar'}
              </button>
            </div>
          </form>

          {hayRegistro && (
            <p className="login__alterno">
              ¿Todavía no tienes cuenta? <Link to="/crear-cuenta">Crear cuenta</Link>
            </p>
          )}

          {hayDemo && (
            <section className="demo" aria-labelledby="demo-titulo">
              <h2 id="demo-titulo"><Icono nombre="flame" />Modo demostración</h2>
              <p>
                Los datos viven solo en este navegador. Elige un perfil para entrar y ver qué puede hacer cada rol; la clave
                de todos está en <code>src/nucleo/config.js</code>.
              </p>
              <ul className="demo__usuarios">
                {CONFIG.demo.usuarios.map((u) => (
                  <li key={u.usuario}>
                    <button type="button" className="boton" disabled={demoActivo === u.usuario} aria-busy={demoActivo === u.usuario} onClick={() => entrarDemo(u)}>
                      {demoActivo === u.usuario ? <Ocupado texto="Entrando…" /> : (
                        <><span>{u.rol}</span><small>{`${u.usuario} · ${u.detalle}`}</small></>
                      )}
                    </button>
                  </li>
                ))}
              </ul>
            </section>
          )}
    </MarcoIngreso>
  );
}
