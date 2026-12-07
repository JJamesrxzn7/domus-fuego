/* =========================================================================
   Reservas
   Principios:
   - El cliente escribe lo mínimo: personas, día y hora se eligen tocando.
   - Validación en cada campo (al salir de él y mientras corrige) y al enviar.
   - Nada en el pasado: los horarios se recalculan cada minuto con la hora de Quito.
   - Límites de longitud en HTML (maxLength) y en JavaScript (por si se pega texto).
   - Errores del servidor traducidos y llevados al campo que corresponde.
   - Un solo envío a la vez; campo trampa y tiempo mínimo contra bots.
   La base de datos vuelve a validar TODO (no se confía en el navegador).
   ========================================================================= */
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router';
import { useAviso } from '../componentes/AvisoGlobal.jsx';
import Icono from '../componentes/Icono.jsx';
import { api, ErrorApi } from '../nucleo/api.js';
import CONFIG from '../nucleo/config.js';
import {
  ahoraQuito, almacen, aMinutos, capitalizar, diaCorto, diaYMes, esFechaValida, fechaLarga,
  horaAmigable, horariosDisponibles, sinTildes, sumarDias, validar,
} from '../nucleo/utilidades.js';
import useTitulo from '../ganchos/useTitulo.js';

const R = CONFIG.reservas;
const CLAVE_DATOS = 'domus-datos-cliente';
const TIEMPO_MINIMO_LLENADO = 3000; // ms: un humano no completa el formulario en menos
const ORDEN_CAMPOS = ['personas', 'fecha', 'hora', 'nombre', 'telefono', 'nota'];

/* ------------------------------- Auxiliares ------------------------------- */

/** Próximos 7 días en los que todavía se puede reservar. */
function proximosDias() {
  const hoy = ahoraQuito().fecha;
  const dias = [];
  for (let i = 0; dias.length < 7 && i <= R.diasMaximos; i++) {
    const f = sumarDias(hoy, i);
    if (horariosDisponibles(f).length) dias.push(f);
  }
  return dias;
}

function etiquetaDia(f) {
  const hoy = ahoraQuito().fecha;
  if (f === hoy) return 'Hoy';
  if (f === sumarDias(hoy, 1)) return 'Mañana';
  return capitalizar(diaCorto(f).replace('.', ''));
}

const franja = (hhmm) => {
  const m = aMinutos(hhmm);
  return m < 15 * 60 ? 'Almuerzo' : m < 18 * 60 ? 'Tarde' : 'Cena';
};

/** Lleva un mensaje de error del servidor al campo que corresponde. */
function campoDelMensaje(mensaje) {
  const m = sinTildes(mensaje);
  if (/telefono|numero/.test(m)) return 'telefono';
  if (/nombre/.test(m)) return 'nombre';
  if (/personas/.test(m)) return 'personas';
  if (/nota|enlace/.test(m)) return 'nota';
  if (/hora|anticipacion/.test(m)) return 'hora';
  if (/fecha|dias adelante|ya pasaron/.test(m)) return 'fecha';
  return null;
}

/** Ficha seleccionable (radio o casilla con aspecto de botón). */
function Ficha({ tipo = 'radio', nombre, valor, marcada, alCambiar, etiqueta, children }) {
  return (
    <label className="ficha">
      <input type={tipo} name={nombre} value={valor} checked={marcada} onChange={alCambiar} aria-label={etiqueta} />
      <span className="ficha__caja">
        <Icono nombre="check" clase="ficha__check" />
        {children}
      </span>
    </label>
  );
}

function ErrorCampo({ id, mensaje }) {
  return <p className="error-campo" id={id} hidden={!mensaje}>{mensaje}</p>;
}

/* --------------------------- Archivo de calendario --------------------------- */
function descargarCalendario(r, avisar) {
  try {
    // Quito está en UTC-5 todo el año (sin horario de verano).
    const [a, m, d] = r.fecha.split('-').map(Number);
    const [h, min] = r.hora.split(':').map(Number);
    const inicio = new Date(Date.UTC(a, m - 1, d, h + 5, min));
    const fin = new Date(inicio.getTime() + 2 * 3600 * 1000);
    const f = (x) => x.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
    const texto = [
      'BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Domus Fuego//Reservas//ES', 'BEGIN:VEVENT',
      `UID:${r.codigo}@domusfuego`, `DTSTAMP:${f(new Date())}`, `DTSTART:${f(inicio)}`, `DTEND:${f(fin)}`,
      `SUMMARY:Reserva en Domus Fuego (${r.personas} ${r.personas === 1 ? 'persona' : 'personas'})`,
      `DESCRIPTION:Código de reserva: ${r.codigo}`,
      `LOCATION:${CONFIG.restaurante.direccion}\\, ${CONFIG.restaurante.ciudad}`,
      'END:VEVENT', 'END:VCALENDAR',
    ].join('\r\n');
    const url = URL.createObjectURL(new Blob([texto], { type: 'text/calendar;charset=utf-8' }));
    const enlace = document.createElement('a');
    enlace.href = url;
    enlace.download = `reserva-domus-fuego-${r.codigo}.ics`;
    document.body.append(enlace);
    enlace.click();
    enlace.remove();
    setTimeout(() => URL.revokeObjectURL(url), 2000);
  } catch (e) {
    console.error('[Domus Fuego] No se pudo crear el archivo de calendario', e);
    avisar('No pudimos crear el archivo de calendario. Anota tu código de reserva, por favor.');
  }
}

/* ================================ PÁGINA ================================ */
export default function Reservas() {
  const avisar = useAviso();

  /* ---------- Estado del formulario ---------- */
  const [reloj, setReloj] = useState(0); // cambia cada minuto: los horarios caducan con el tiempo
  const [personas, setPersonas] = useState(2);
  const [grupoGrande, setGrupoGrande] = useState(false);
  const [fecha, setFecha] = useState(() => proximosDias()[0] || '');
  const [otraFecha, setOtraFecha] = useState(false);
  const [calendario, setCalendario] = useState('');
  const [hora, setHora] = useState('');
  const [nombre, setNombre] = useState('');
  const [telefono, setTelefono] = useState('');
  const [recordar, setRecordar] = useState(true);
  const [datosRecordados, setDatosRecordados] = useState(false);
  const [ocasion, setOcasion] = useState('');
  const [nota, setNota] = useState('');
  const [notaAbierta, setNotaAbierta] = useState(false);
  const [trampa, setTrampa] = useState('');

  /* ---------- Errores, envío y confirmación ---------- */
  const [errores, setErrores] = useState({});
  const [resumenVisible, setResumenVisible] = useState(false);
  const [errorEnvio, setErrorEnvio] = useState(null); // { mensaje, sinReintento }
  const [enviando, setEnviando] = useState(false);
  const [reserva, setReserva] = useState(null); // datos de la reserva confirmada
  const cargadoEn = useRef(Date.now());
  const [enfocar, setEnfocar] = useState(null); // 'resumen' | 'envio' | 'confirmacion' | 'titulo'

  const refs = {
    form: useRef(null), resumen: useRef(null), envio: useRef(null), nombre: useRef(null),
    telefono: useRef(null), nota: useRef(null), grupoHora: useRef(null), confirmacion: useRef(null), titulo: useRef(null),
  };

  useTitulo(reserva ? 'Reserva recibida · Domus Fuego' : 'Reservar mesa · Domus Fuego', 'Reserva tu mesa en Domus Fuego en menos de un minuto: elige personas, día y hora.');

  /* ---------- Horarios disponibles (se recalculan con el reloj) ---------- */
  // eslint-disable-next-line react-hooks/exhaustive-deps
  const dias = useMemo(() => proximosDias(), [reloj]);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  const horas = useMemo(() => horariosDisponibles(fecha), [fecha, reloj]);

  const ponerError = useCallback((campo, mensaje) => {
    setErrores((e) => ({ ...e, [campo]: mensaje || null }));
    if (campo === 'nota' && mensaje) setNotaAbierta(true);
  }, []);

  // Cada minuto y al volver a la pestaña: si el día o la hora elegidos ya no sirven, se corrigen.
  useEffect(() => {
    const tic = () => setReloj((n) => n + 1);
    const id = setInterval(tic, 60 * 1000);
    const alVolver = () => document.visibilityState === 'visible' && tic();
    document.addEventListener('visibilitychange', alVolver);
    return () => {
      clearInterval(id);
      document.removeEventListener('visibilitychange', alVolver);
    };
  }, []);
  useEffect(() => {
    if (reloj === 0 || enviando || reserva) return;
    if (!otraFecha && !dias.includes(fecha)) setFecha(dias[0] || '');
  }, [reloj]); // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => {
    if (hora && !horas.includes(hora)) {
      setHora('');
      if (reloj > 0) ponerError('hora', 'La hora que elegiste ya no está disponible. Elige otra, por favor.');
    }
  }, [horas]); // eslint-disable-line react-hooks/exhaustive-deps

  // Datos recordados de la última reserva (validados antes de usarlos).
  useEffect(() => {
    const guardados = almacen.leer('localStorage', CLAVE_DATOS);
    if (!guardados || typeof guardados !== 'object') return;
    const n = validar.nombre(guardados.nombre);
    const t = validar.telefono(guardados.telefono);
    if (n.ok && t.ok) {
      setNombre(n.valor);
      setTelefono(t.valor);
      setDatosRecordados(true);
    } else {
      almacen.borrar('localStorage', CLAVE_DATOS);
    }
  }, []);

  // Foco después de dibujar (resumen de errores, error de envío, confirmación).
  useEffect(() => {
    if (!enfocar) return;
    const nodo = { resumen: refs.resumen, envio: refs.envio, confirmacion: refs.confirmacion, titulo: refs.titulo }[enfocar]?.current;
    if (nodo) {
      if (enfocar === 'confirmacion' || enfocar === 'titulo') window.scrollTo(0, 0);
      else nodo.scrollIntoView({ block: enfocar === 'envio' ? 'center' : 'start' });
      nodo.focus({ preventScroll: true });
    }
    setEnfocar(null);
  }, [enfocar]); // eslint-disable-line react-hooks/exhaustive-deps

  /* ------------------------------ Validación ------------------------------ */
  const validarCampo = (campo, v = {}) => {
    switch (campo) {
      case 'personas': return validar.personas(v.personas ?? personas);
      case 'fecha': return validar.fecha(v.fecha ?? fecha);
      case 'hora': return validar.hora(v.fecha ?? fecha, v.hora ?? hora);
      case 'nombre': return validar.nombre(v.nombre ?? nombre);
      case 'telefono': return validar.telefono(v.telefono ?? telefono);
      case 'nota': return validar.nota(v.nota ?? nota);
      default: return { ok: true };
    }
  };

  /** Si el campo ya muestra un error, se revalida: el mensaje desaparece apenas se corrige. */
  const revalidarSiHayError = (campo, v) => {
    if (!errores[campo]) return;
    const r = validarCampo(campo, v);
    ponerError(campo, r.ok ? null : r.error);
  };

  const erroresVisibles = ORDEN_CAMPOS.filter((c) => errores[c]);
  const mostrarResumen = resumenVisible && erroresVisibles.length > 0;

  /** Enfoca el campo de un error al tocar su enlace en el resumen. */
  const irAlCampo = (campo) => {
    const f = refs.form.current;
    const destino = {
      personas: () => f.querySelector('input[name="personas"]:checked') || f.querySelector('input[name="personas"]'),
      fecha: () => f.querySelector('input[name="fecha"]:checked') || f.querySelector('input[name="fecha"]'),
      hora: () => f.querySelector('input[name="hora"]') || refs.grupoHora.current,
      nombre: () => refs.nombre.current,
      telefono: () => refs.telefono.current,
      nota: () => refs.nota.current,
    }[campo]?.();
    if (destino) {
      destino.scrollIntoView({ block: 'center' });
      destino.focus({ preventScroll: true });
    }
  };

  /* -------------------------------- Envío -------------------------------- */
  const mostrarErrorEnvio = (mensaje, sinReintento) => {
    setErrorEnvio({ mensaje, sinReintento });
    setEnfocar('envio');
  };

  async function enviar(e) {
    e.preventDefault();
    if (enviando) return; // evita dobles envíos
    setErrorEnvio(null);

    // Antibots: campo trampa lleno o formulario completado en tiempo imposible.
    if (trampa || Date.now() - cargadoEn.current < TIEMPO_MINIMO_LLENADO) {
      mostrarErrorEnvio('No pudimos procesar el envío. Revisa tus datos y vuelve a intentarlo en unos segundos.');
      return;
    }

    // Por si el cliente dejó la página abierta y la hora elegida ya pasó.
    const horaVigente = horariosDisponibles(fecha).includes(hora) ? hora : '';
    if (horaVigente !== hora) setHora('');

    const datos = {};
    const nuevos = {};
    for (const campo of ORDEN_CAMPOS) {
      // Si la fecha ya es inválida, el error de la hora sería redundante.
      if (campo === 'hora' && !datos.fecha) { nuevos.hora = null; continue; }
      const r = validarCampo(campo, { hora: horaVigente });
      if (r.ok) datos[campo] = r.valor;
      else nuevos[campo] = r.error;
    }
    datos.ocasion = validar.ocasion(ocasion).valor ?? null;
    setErrores(nuevos);
    if (nuevos.nota) setNotaAbierta(true);
    if (ORDEN_CAMPOS.some((c) => nuevos[c])) {
      setResumenVisible(true);
      setEnfocar('resumen');
      return;
    }
    setResumenVisible(false);

    setEnviando(true);
    try {
      const codigo = await api.crearReserva(datos);
      if (recordar) almacen.guardar('localStorage', CLAVE_DATOS, { nombre: datos.nombre, telefono: datos.telefono });
      else almacen.borrar('localStorage', CLAVE_DATOS);
      setReserva({ codigo, ...datos });
      setEnfocar('confirmacion');
    } catch (err) {
      if (err instanceof ErrorApi) {
        const campo = err.tipo === 'regla' ? campoDelMensaje(err.message) : null;
        if (campo) {
          if (campo === 'hora' || campo === 'fecha') setReloj((n) => n + 1);
          ponerError(campo, err.message);
          setResumenVisible(true);
          setEnfocar('resumen');
        } else {
          mostrarErrorEnvio(err.message, err.tipo === 'respuesta' && !err.reintentable);
        }
      } else {
        console.error('[Domus Fuego] Error inesperado al reservar', err);
        mostrarErrorEnvio('Ocurrió un error inesperado. Inténtalo de nuevo en unos segundos.');
      }
    } finally {
      setEnviando(false);
    }
  }

  function nuevaReserva() {
    setHora('');
    setOcasion('');
    setNota('');
    setNotaAbierta(false);
    setErrores({});
    setReserva(null);
    cargadoEn.current = Date.now();
    setReloj((n) => n + 1);
    setEnfocar('titulo');
  }

  /* ------------------------------ Eventos de campos ------------------------------ */
  const elegirPersonas = (valor) => {
    const grande = valor === 'mas';
    const n = grande ? Math.max(9, personas) : Number(valor);
    setGrupoGrande(grande);
    setPersonas(n);
    revalidarSiHayError('personas', { personas: n });
  };

  const elegirDia = (valor) => {
    if (valor === 'otra') {
      setOtraFecha(true);
      if (!calendario) setCalendario(fecha);
      requestAnimationFrame(() => document.getElementById('fecha-calendario')?.focus());
    } else {
      setOtraFecha(false);
      setFecha(valor);
    }
    ponerError('fecha', null);
    revalidarSiHayError('hora', { fecha: valor === 'otra' ? fecha : valor });
  };

  const cambiarCalendario = (valor) => {
    setCalendario(valor);
    const r = validar.fecha(valor);
    setFecha(esFechaValida(valor) ? valor : '');
    ponerError('fecha', r.ok ? null : r.error);
  };

  const cambiarNombre = (valor) => {
    const v = valor.slice(0, R.largoNombre);
    setNombre(v);
    revalidarSiHayError('nombre', { nombre: v });
  };
  const salirNombre = () => {
    if (!nombre.trim()) return; // no regañar por un campo que aún no llenó
    const limpio = nombre.trim().replace(/\s+/g, ' ');
    setNombre(limpio);
    const r = validar.nombre(limpio);
    ponerError('nombre', r.ok ? null : r.error);
  };

  // Teléfono: solo se aceptan dígitos, +, espacios, guiones y paréntesis.
  const cambiarTelefono = (valor) => {
    const filtrado = valor.replace(/[^\d+\s()-]/g, '');
    const limpio = filtrado.slice(0, R.largoTelefono);
    setTelefono(limpio);
    if (filtrado !== valor) {
      ponerError('telefono', 'El teléfono solo puede tener números.');
      return;
    }
    revalidarSiHayError('telefono', { telefono: limpio });
  };
  const salirTelefono = () => {
    if (!telefono.trim()) return;
    const r = validar.telefono(telefono);
    ponerError('telefono', r.ok ? null : r.error);
  };

  const cambiarNota = (valor) => {
    const v = valor.slice(0, R.largoNota);
    setNota(v);
    const r = validar.nota(v);
    ponerError('nota', r.ok ? null : r.error);
  };

  /* ------------------------------ Textos derivados ------------------------------ */
  const resumen = [
    `${personas} ${personas === 1 ? 'persona' : 'personas'}`,
    ...(fecha ? [fechaLarga(fecha)] : []),
    hora ? horaAmigable(hora) : 'falta elegir la hora',
  ].join(' · ');

  const gruposHoras = useMemo(() => {
    const g = {};
    horas.forEach((h) => (g[franja(h)] = g[franja(h)] || []).push(h));
    return Object.entries(g);
  }, [horas]);

  const restantesNota = R.largoNota - nota.length;
  const hoy = ahoraQuito().fecha;
  const { whatsapp, telefono: telRestaurante } = CONFIG.restaurante;

  /* ================================ VISTA ================================ */
  if (reserva) {
    return (
      <section className="seccion reserva-lista" aria-labelledby="titulo-confirmacion">
        <div className="contenedor contenedor--estrecho">
          <div className="tarjeta-confirmacion">
            <Icono nombre="circle-check" clase="tarjeta-confirmacion__icono" />
            <h1 id="titulo-confirmacion" className="titulo-confirmacion" tabIndex={-1} ref={refs.confirmacion}>
              ¡Listo, {reserva.nombre.split(' ')[0]}! Recibimos tu reserva
            </h1>
            <dl className="datos-reserva">
              <div><dt>Código</dt><dd className="codigo">{reserva.codigo}</dd></div>
              <div><dt>Día</dt><dd>{capitalizar(fechaLarga(reserva.fecha))}</dd></div>
              <div><dt>Hora</dt><dd>{horaAmigable(reserva.hora)}</dd></div>
              <div><dt>Personas</dt><dd>{reserva.personas}</dd></div>
              {reserva.ocasion && <div><dt>Ocasión</dt><dd>{reserva.ocasion}</dd></div>}
            </dl>
            <p>
              Tu reserva está <strong>pendiente de confirmación</strong>. Te escribiremos o llamaremos al{' '}
              <strong>{reserva.telefono}</strong> para confirmarla. Si necesitas cambiarla, menciona tu código.
            </p>
            <div className="grupo-botones grupo-botones--centrado">
              <button type="button" className="boton boton--dorado" onClick={() => descargarCalendario(reserva, avisar)}>
                <Icono nombre="calendar-plus" /> Añadir a mi calendario
              </button>
              <Link to="/carta" className="boton boton--contorno">Ver la carta</Link>
            </div>
            <button type="button" className="enlace boton-texto" onClick={nuevaReserva}>Hacer otra reserva</button>
          </div>
        </div>
      </section>
    );
  }

  return (
    <>
      <section className="cabecera-pagina" aria-labelledby="titulo-reservas">
        <div className="contenedor">
          <h1 id="titulo-reservas" tabIndex={-1} ref={refs.titulo}>Reserva tu mesa</h1>
          <p className="subtitulo">Elige cuántos son, el día y la hora. Solo te pedimos tu nombre y teléfono.</p>
        </div>
      </section>

      <div className="contenedor reserva">
        <form className="formulario-reserva" ref={refs.form} noValidate aria-describedby="nota-obligatorios" onSubmit={enviar}>
          <p id="nota-obligatorios" className="nota-campos">Todos los campos son obligatorios, salvo los marcados como <em>opcional</em>.</p>

          <div className="alerta alerta--error" tabIndex={-1} ref={refs.resumen} role={mostrarResumen ? 'alert' : undefined} hidden={!mostrarResumen}>
            <h2 className="alerta__titulo">
              <Icono nombre="circle-alert" />{' '}
              <span>{erroresVisibles.length === 1 ? 'Revisa este dato:' : `Revisa estos ${erroresVisibles.length} datos:`}</span>
            </h2>
            <ul>
              {erroresVisibles.map((c) => (
                <li key={c}><a href={`#error-${c}`} onClick={(e) => { e.preventDefault(); irAlCampo(c); }}>{errores[c]}</a></li>
              ))}
            </ul>
          </div>

          {/* 1. PERSONAS */}
          <fieldset className="paso" aria-describedby="error-personas">
            <legend><span className="paso__numero" aria-hidden="true">1</span> ¿Cuántas personas?</legend>
            <div className="fichas">
              {[1, 2, 3, 4, 5, 6, 7, 8].map((n) => (
                <Ficha key={n} nombre="personas" valor={n} marcada={!grupoGrande && personas === n} alCambiar={() => elegirPersonas(String(n))}>{n}</Ficha>
              ))}
              <Ficha nombre="personas" valor="mas" marcada={grupoGrande} alCambiar={() => elegirPersonas('mas')}>9 o más</Ficha>
            </div>
            {grupoGrande && (
              <div className="contador">
                <button type="button" className="contador__boton" disabled={personas <= 9} onClick={() => setPersonas((n) => Math.max(9, n - 1))}>
                  <Icono nombre="minus" /><span className="sr-only">Una persona menos</span>
                </button>
                <output className="contador__valor" aria-live="polite">{personas} personas</output>
                <button type="button" className="contador__boton" disabled={personas >= R.maxPersonas} onClick={() => setPersonas((n) => Math.min(R.maxPersonas, n + 1))}>
                  <Icono nombre="plus" /><span className="sr-only">Una persona más</span>
                </button>
              </div>
            )}
            {grupoGrande && personas >= R.maxPersonas && (
              <p className="ayuda">¿Son más de {R.maxPersonas}? Escríbelo en la nota y te contactamos para organizar el evento.</p>
            )}
            <ErrorCampo id="error-personas" mensaje={errores.personas} />
          </fieldset>

          {/* 2. DÍA */}
          <fieldset className="paso" aria-describedby="error-fecha">
            <legend><span className="paso__numero" aria-hidden="true">2</span> ¿Qué día?</legend>
            <div className="fichas fichas--dias">
              {dias.map((d) => (
                <Ficha key={d} nombre="fecha" valor={d} marcada={!otraFecha && fecha === d} alCambiar={() => elegirDia(d)} etiqueta={capitalizar(fechaLarga(d))}>
                  <span className="ficha__principal">{etiquetaDia(d)}</span>
                  <span className="ficha__secundario">{diaYMes(d)}</span>
                </Ficha>
              ))}
              <Ficha nombre="fecha" valor="otra" marcada={otraFecha} alCambiar={() => elegirDia('otra')}>
                <span className="ficha__principal">Otra fecha</span>
                <span className="ficha__secundario">Calendario</span>
              </Ficha>
            </div>
            {otraFecha && (
              <div className="campo campo--corto">
                <label htmlFor="fecha-calendario">Elige la fecha</label>
                <input
                  id="fecha-calendario" name="fecha_calendario" type="date" aria-describedby="fecha-elegida-texto"
                  min={hoy} max={sumarDias(hoy, R.diasMaximos)} value={calendario} onChange={(e) => cambiarCalendario(e.target.value)}
                />
                <p className="ayuda" id="fecha-elegida-texto">{esFechaValida(calendario) ? capitalizar(fechaLarga(calendario)) : ''}</p>
              </div>
            )}
            <ErrorCampo id="error-fecha" mensaje={errores.fecha} />
          </fieldset>

          {/* 3. HORA */}
          <fieldset className="paso" tabIndex={-1} ref={refs.grupoHora} aria-describedby="error-hora">
            <legend><span className="paso__numero" aria-hidden="true">3</span> ¿A qué hora?</legend>
            <div>
              {!horas.length && (
                <p className="ayuda">{fecha ? 'Ese día no tenemos horarios disponibles. Elige otro día, por favor.' : 'Primero elige un día.'}</p>
              )}
              {gruposHoras.map(([nombreFranja, lista]) => {
                const idTitulo = `franja-${sinTildes(nombreFranja)}`;
                return (
                  <div className="franja" key={nombreFranja}>
                    <p className="franja__titulo" id={idTitulo}>{nombreFranja}</p>
                    <div className="fichas fichas--horas" role="group" aria-labelledby={idTitulo}>
                      {lista.map((h) => (
                        <Ficha key={h} nombre="hora" valor={h} marcada={hora === h} alCambiar={() => { setHora(h); ponerError('hora', null); }}>
                          {horaAmigable(h)}
                        </Ficha>
                      ))}
                    </div>
                  </div>
                );
              })}
            </div>
            <ErrorCampo id="error-hora" mensaje={errores.hora} />
          </fieldset>

          {/* 4. DATOS */}
          <fieldset className="paso">
            <legend><span className="paso__numero" aria-hidden="true">4</span> ¿A nombre de quién?</legend>
            {datosRecordados && (
              <p className="ayuda ayuda--exito"><Icono nombre="check" /> Completamos tus datos de la última vez.</p>
            )}
            <div className="campos-fila">
              <div className="campo">
                <label htmlFor="nombre">Nombre</label>
                <input
                  id="nombre" name="nombre" type="text" required minLength={2} maxLength={R.largoNombre} ref={refs.nombre}
                  autoComplete="name" autoCapitalize="words" spellCheck="false" aria-describedby="error-nombre"
                  aria-invalid={errores.nombre ? true : undefined} value={nombre}
                  onChange={(e) => cambiarNombre(e.target.value)} onBlur={salirNombre}
                />
                <ErrorCampo id="error-nombre" mensaje={errores.nombre} />
              </div>
              <div className="campo">
                <label htmlFor="telefono">Celular o teléfono</label>
                <input
                  id="telefono" name="telefono" type="tel" required maxLength={R.largoTelefono} inputMode="tel" ref={refs.telefono}
                  autoComplete="tel" placeholder="0991234567" aria-describedby="ayuda-telefono error-telefono"
                  aria-invalid={errores.telefono ? true : undefined} value={telefono}
                  onChange={(e) => cambiarTelefono(e.target.value)} onBlur={salirTelefono}
                />
                <p id="ayuda-telefono" className="ayuda">Celular de 10 dígitos o fijo con código (02…). Solo lo usamos para confirmar tu reserva.</p>
                <ErrorCampo id="error-telefono" mensaje={errores.telefono} />
              </div>
            </div>
            <label className="casilla">
              <input type="checkbox" name="recordar" checked={recordar} onChange={(e) => setRecordar(e.target.checked)} />
              <span>Recordar mis datos en este dispositivo</span>
            </label>
            {/* Campo trampa para bots: las personas no lo ven ni lo usan. */}
            <div className="trampa" aria-hidden="true">
              <label htmlFor="sitio_web">No llenar este campo</label>
              <input id="sitio_web" name="sitio_web" type="text" tabIndex={-1} autoComplete="off" value={trampa} onChange={(e) => setTrampa(e.target.value)} />
            </div>
          </fieldset>

          {/* 5. OPCIONALES */}
          <fieldset className="paso paso--opcional">
            <legend>¿Es una ocasión especial? <span className="opcional">(opcional)</span></legend>
            <div className="fichas">
              {R.ocasiones.map((o) => (
                <Ficha key={o} tipo="checkbox" nombre="ocasion" valor={o} marcada={ocasion === o} alCambiar={(e) => setOcasion(e.target.checked ? o : '')}>{o}</Ficha>
              ))}
            </div>
            <details className="desplegable" open={notaAbierta} onToggle={(e) => setNotaAbierta(e.currentTarget.open)}>
              <summary>Añadir una nota <span className="opcional">(opcional)</span></summary>
              <div className="campo">
                <label htmlFor="nota">Nota para el restaurante</label>
                <textarea
                  id="nota" name="nota" rows={3} maxLength={R.largoNota} ref={refs.nota} value={nota}
                  placeholder="Ej.: silla para bebé, alergia al maní, mesa tranquila…" aria-describedby="contador-nota error-nota"
                  aria-invalid={errores.nota ? true : undefined} onChange={(e) => cambiarNota(e.target.value)}
                />
                <p id="contador-nota" className="ayuda" aria-live="polite">
                  {restantesNota} {restantesNota === 1 ? 'carácter disponible' : 'caracteres disponibles'}.
                </p>
                <ErrorCampo id="error-nota" mensaje={errores.nota} />
              </div>
            </details>
          </fieldset>

          <div className="alerta alerta--error" tabIndex={-1} ref={refs.envio} role={errorEnvio ? 'alert' : undefined} hidden={!errorEnvio}>
            <h2 className="alerta__titulo"><Icono nombre="circle-alert" /> No pudimos registrar tu reserva</h2>
            <p>{errorEnvio?.mensaje}</p>
            <p>
              {errorEnvio && !errorEnvio.sinReintento && 'Tus datos siguen aquí: puedes intentarlo de nuevo. '}
              {whatsapp ? (
                <>También puedes <a href={`https://wa.me/${encodeURIComponent(whatsapp)}`} target="_blank" rel="noopener noreferrer">escribirnos por WhatsApp</a>.</>
              ) : telRestaurante ? (
                <>También puedes llamarnos al <a href={`tel:${telRestaurante}`}>{telRestaurante}</a>.</>
              ) : null}
            </p>
          </div>

          <div className="envio">
            <p className="envio__resumen" aria-live="polite"><strong>Tu reserva:</strong> {resumen}</p>
            <button type="submit" className="boton boton--primario boton--grande boton--ancho" disabled={enviando} aria-busy={enviando}>
              {enviando ? (
                <span><Icono nombre="loader-circle" clase="icono girando" /> Enviando reserva…</span>
              ) : (
                <span>Confirmar reserva</span>
              )}
            </button>
            <p className="ayuda centrado">Sin costo. Puedes cancelarla avisándonos con tu código.</p>
          </div>
        </form>
      </div>
    </>
  );
}
