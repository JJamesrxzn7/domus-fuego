/* =========================================================================
   DOMUS FUEGO · Utilidades: fechas en hora de Quito, formatos, almacenamiento
   y validaciones. Son funciones puras (no tocan el DOM): React se encarga de pintar.
   ========================================================================= */
import CONFIG from './config.js';

const R = CONFIG.reservas;

/* ---------------------------- Fechas y horas ---------------------------- */

/** Fecha (AAAA-MM-DD) y minutos del día actuales en Quito, sin importar la zona del dispositivo. */
export function ahoraQuito() {
  const partes = new Intl.DateTimeFormat('en-CA', {
    timeZone: CONFIG.restaurante.zonaHoraria,
    year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  }).formatToParts(new Date());
  const v = (tipo) => (partes.find((p) => p.type === tipo) || {}).value || '00';
  return { fecha: `${v('year')}-${v('month')}-${v('day')}`, minutos: Number(v('hour')) * 60 + Number(v('minute')) };
}

/** ¿Es una fecha real con formato AAAA-MM-DD? (rechaza 2026-02-31, textos, etc.) */
export function esFechaValida(texto) {
  if (typeof texto !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(texto)) return false;
  const [a, m, d] = texto.split('-').map(Number);
  const f = new Date(Date.UTC(a, m - 1, d));
  return f.getUTCFullYear() === a && f.getUTCMonth() === m - 1 && f.getUTCDate() === d;
}

export function sumarDias(fecha, dias) {
  const [a, m, d] = fecha.split('-').map(Number);
  return new Date(Date.UTC(a, m - 1, d + dias)).toISOString().slice(0, 10);
}

export function diaSemana(fecha) {
  const [a, m, d] = fecha.split('-').map(Number);
  return new Date(Date.UTC(a, m - 1, d)).getUTCDay();
}

const formatoFecha = (opciones) => (fecha) => {
  const [a, m, d] = fecha.split('-').map(Number);
  return new Intl.DateTimeFormat('es-EC', { timeZone: 'UTC', ...opciones }).format(new Date(Date.UTC(a, m - 1, d)));
};
export const fechaLarga = formatoFecha({ weekday: 'long', day: 'numeric', month: 'long' });
export const diaCorto = formatoFecha({ weekday: 'short' });
export const diaYMes = formatoFecha({ day: 'numeric', month: 'short' });

export const aMinutos = (hhmm) => {
  const [h, m] = hhmm.split(':').map(Number);
  return h * 60 + m;
};
export const aHora = (min) => `${String(Math.floor(min / 60)).padStart(2, '0')}:${String(min % 60).padStart(2, '0')}`;

/** "19:30" → "7:30 p. m." */
export function horaAmigable(hhmm) {
  const [h, m] = hhmm.split(':').map(Number);
  const h12 = h % 12 === 0 ? 12 : h % 12;
  return `${h12}:${String(m).padStart(2, '0')} ${h < 12 ? 'a. m.' : 'p. m.'}`;
}

export const capitalizar = (t) => (t ? t.charAt(0).toUpperCase() + t.slice(1) : t);

const NOMBRES_DIAS = ['Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado'];

/** Agrupa días seguidos con el mismo horario: [{dias: 'Lunes a jueves', horas: '12:00 p. m. – 10:00 p. m.'}] */
export function horarioAgrupado() {
  const grupos = [];
  [1, 2, 3, 4, 5, 6, 0].forEach((d) => {
    const h = CONFIG.restaurante.horario[d];
    const horas = h ? `${horaAmigable(h.abre)} – ${horaAmigable(h.cierra)}` : 'Cerrado';
    const ultimo = grupos[grupos.length - 1];
    if (ultimo && ultimo.horas === horas) ultimo.hasta = d;
    else grupos.push({ desde: d, hasta: d, horas });
  });
  return grupos.map((g) => ({
    dias: g.desde === g.hasta ? NOMBRES_DIAS[g.desde] : `${NOMBRES_DIAS[g.desde]} a ${NOMBRES_DIAS[g.hasta].toLowerCase()}`,
    horas: g.horas,
  }));
}

export function horarioDeHoy() {
  const h = CONFIG.restaurante.horario[diaSemana(ahoraQuito().fecha)];
  return h ? `Hoy: ${horaAmigable(h.abre)} – ${horaAmigable(h.cierra)}` : 'Hoy cerramos';
}

/** Horarios que se pueden reservar ese día (si es hoy, solo los que cumplen la anticipación mínima). */
export function horariosDisponibles(fecha) {
  if (!esFechaValida(fecha)) return [];
  const h = CONFIG.restaurante.horario[diaSemana(fecha)];
  if (!h) return [];
  const ahora = ahoraQuito();
  if (fecha < ahora.fecha || fecha > sumarDias(ahora.fecha, R.diasMaximos)) return [];
  const lista = [];
  for (let m = aMinutos(h.abre); m <= aMinutos(h.cierra) - R.minutosAntesDelCierre; m += R.intervaloMinutos) {
    if (fecha === ahora.fecha && m < ahora.minutos + R.anticipacionMinutos) continue;
    lista.push(aHora(m));
  }
  return lista;
}

/* ------------------------------- Formatos ------------------------------- */

export const precio = (valor) => (Number.isFinite(valor) ? `$${valor.toFixed(2)}` : '');

export const sinTildes = (t) => String(t).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

/* ------------------------------ Almacenamiento ------------------------------
   localStorage/sessionStorage pueden fallar (modo privado, cuota llena): nunca deben romper la página. */
export const almacen = {
  leer(tipo, clave) {
    try {
      const t = window[tipo].getItem(clave);
      return t ? JSON.parse(t) : null;
    } catch {
      return null;
    }
  },
  guardar(tipo, clave, valor) {
    try {
      window[tipo].setItem(clave, JSON.stringify(valor));
    } catch {
      /* sin espacio o bloqueado: se ignora */
    }
  },
  borrar(tipo, clave) {
    try {
      window[tipo].removeItem(clave);
    } catch {
      /* ignorado */
    }
  },
};

/* ------------------------------ Validaciones -----------------------------
   Son las MISMAS reglas que aplica la base de datos (sp_reserva_crear), para
   avisar al cliente antes de enviar. La base vuelve a validar todo.
   Cada función devuelve { ok, valor, error }.
   ------------------------------------------------------------------------- */
const LETRAS = 'A-Za-zÁÉÍÓÚÜÑáéíóúüñ';

export const validar = {
  nombre(texto) {
    const valor = String(texto || '').trim().replace(/\s+/g, ' ');
    if (!valor) return { ok: false, error: 'Escribe tu nombre para saber a quién esperamos.' };
    if (valor.length > R.largoNombre) return { ok: false, error: `El nombre puede tener máximo ${R.largoNombre} caracteres.` };
    if (!new RegExp(`^[${LETRAS}' .-]+$`).test(valor)) return { ok: false, error: 'El nombre solo puede tener letras y espacios (sin números ni símbolos).' };
    if (valor.replace(new RegExp(`[^${LETRAS}]`, 'g'), '').length < 2) return { ok: false, error: 'Escribe al menos 2 letras.' };
    if (/([a-záéíóúñ])\1{3,}/i.test(valor)) return { ok: false, error: 'Revisa tu nombre: tiene letras repetidas de más.' };
    return { ok: true, valor };
  },

  telefono(texto) {
    const crudo = String(texto || '').trim();
    if (!crudo) return { ok: false, error: 'Escribe tu número para poder confirmar la reserva.' };
    if (crudo.length > 20) return { ok: false, error: 'El número es demasiado largo.' };
    let tel = crudo.replace(/[\s().-]/g, '');
    if (!/^\+?\d+$/.test(tel)) return { ok: false, error: 'El teléfono solo puede tener números.' };
    if (tel.startsWith('+593')) tel = '0' + tel.slice(4);
    else if (tel.startsWith('593') && (tel.length === 11 || tel.length === 12)) tel = '0' + tel.slice(3);

    let abonado;
    if (/^09\d{8}$/.test(tel)) abonado = tel.slice(2);
    else if (/^0[2-7]\d{7}$/.test(tel)) abonado = tel.slice(2);
    else if (/^\+[1-9]\d{7,13}$/.test(tel)) abonado = tel.slice(-8);
    else if (/^09\d*$/.test(tel)) return { ok: false, error: `El celular debe tener 10 dígitos (tiene ${tel.length}).` };
    else return { ok: false, error: 'Escribe un celular de 10 dígitos (09XXXXXXXX) o un fijo con su código (02XXXXXXX).' };

    const distintos = new Set(abonado.split('')).size;
    if (/^(\d)\1+$/.test(abonado) || '0123456789012'.includes(abonado) || '9876543210987'.includes(abonado) || distintos < 3) {
      return { ok: false, error: 'Ese número no parece real. Escribe un número donde podamos contactarte.' };
    }
    return { ok: true, valor: tel };
  },

  personas(n) {
    if (!Number.isInteger(n) || n < 1 || n > R.maxPersonas) {
      return { ok: false, error: `Por la web reservamos de 1 a ${R.maxPersonas} personas.` };
    }
    return { ok: true, valor: n };
  },

  fecha(fecha) {
    const hoy = ahoraQuito().fecha;
    if (!esFechaValida(fecha)) return { ok: false, error: 'Elige un día para tu reserva.' };
    if (fecha < hoy) return { ok: false, error: 'Esa fecha ya pasó. Elige hoy o un día futuro.' };
    if (fecha > sumarDias(hoy, R.diasMaximos)) return { ok: false, error: `Solo aceptamos reservas hasta ${R.diasMaximos} días adelante.` };
    if (!CONFIG.restaurante.horario[diaSemana(fecha)]) return { ok: false, error: 'Ese día no abrimos. Elige otro día.' };
    if (!horariosDisponibles(fecha).length) return { ok: false, error: 'Ese día ya no quedan horarios disponibles. Elige otro día.' };
    return { ok: true, valor: fecha };
  },

  hora(fecha, hora) {
    if (!hora) return { ok: false, error: 'Elige la hora a la que llegarás.' };
    if (!/^\d{2}:\d{2}$/.test(hora) || !horariosDisponibles(fecha).includes(hora)) {
      return { ok: false, error: 'Esa hora ya no está disponible (pudo haber pasado). Elige otra.' };
    }
    return { ok: true, valor: hora };
  },

  ocasion(texto) {
    if (!texto) return { ok: true, valor: null };
    return R.ocasiones.includes(texto) ? { ok: true, valor: texto } : { ok: false, error: 'Elige una ocasión de la lista.' };
  },

  nota(texto) {
    // Quita caracteres de control invisibles y espacios sobrantes.
    // eslint-disable-next-line no-control-regex
    const valor = String(texto || '').replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '').trim();
    if (!valor) return { ok: true, valor: null };
    if (valor.length > R.largoNota) return { ok: false, error: `La nota puede tener máximo ${R.largoNota} caracteres.` };
    if (/[<>{}]/.test(valor) || /(https?:\/\/|www\.)/i.test(valor)) {
      return { ok: false, error: 'La nota no puede tener enlaces ni los símbolos < > { }.' };
    }
    return { ok: true, valor };
  },
};
