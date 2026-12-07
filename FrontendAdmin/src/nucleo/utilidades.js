/* =========================================================================
   DOMUS FUEGO ERP · Utilidades
   - Creación segura del DOM (solo textContent: nunca innerHTML con datos).
   - Formatos de moneda, números, fechas y horas (zona horaria de Quito).
   - Almacenamiento local seguro (no falla si el navegador lo bloquea).
   ========================================================================= */
import DF from './df.js';

const ZONA = 'America/Guayaquil';

/* ------------------------------ FORMATOS ------------------------------ */
const fmtMoneda = new Intl.NumberFormat('es-EC', { style: 'currency', currency: 'USD', minimumFractionDigits: 2 });
DF.moneda = (v) => (v === null || v === undefined || v === '' || !Number.isFinite(Number(v)) ? '—' : fmtMoneda.format(Number(v)));
DF.numero = (v, decimales) => {
  if (v === null || v === undefined || v === '' || !Number.isFinite(Number(v))) return '—';
  return new Intl.NumberFormat('es-EC', { minimumFractionDigits: 0, maximumFractionDigits: decimales ?? 4 }).format(Number(v));
};

const fmtFecha = new Intl.DateTimeFormat('es-EC', { timeZone: ZONA, day: '2-digit', month: 'short', year: 'numeric' });
const fmtFechaHora = new Intl.DateTimeFormat('es-EC', { timeZone: ZONA, day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
/** 'YYYY-MM-DD' → "05 dic 2026" (sin desfase de zona horaria) */
DF.fecha = (v) => {
  if (!v) return '—';
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(v));
  if (m) return fmtFecha.format(new Date(Date.UTC(+m[1], +m[2] - 1, +m[3], 12)));
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : fmtFecha.format(d);
};
DF.fechaHora = (v) => {
  if (!v) return '—';
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? String(v) : fmtFechaHora.format(d);
};
DF.hora = (v) => {
  if (!v) return '—';
  const [h, m] = String(v).split(':').map(Number);
  if (!Number.isFinite(h)) return String(v);
  return `${((h + 11) % 12) + 1}:${String(m || 0).padStart(2, '0')} ${h < 12 ? 'a. m.' : 'p. m.'}`;
};

/** Fecha y hora actuales en Quito: {fecha: 'YYYY-MM-DD', hora: 'HH:MM'} */
DF.ahora = function () {
  const p = Object.fromEntries(new Intl.DateTimeFormat('en-CA', { timeZone: ZONA, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
    .formatToParts(new Date()).map((x) => [x.type, x.value]));
  return { fecha: `${p.year}-${p.month}-${p.day}`, hora: `${p.hour}:${p.minute}` };
};
DF.sumarDias = function (fecha, dias) {
  const [a, m, d] = fecha.split('-').map(Number);
  const f = new Date(Date.UTC(a, m - 1, d + dias));
  return f.toISOString().slice(0, 10);
};

DF.sinTildes = (t) => String(t || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

/* ------------------------------ ALMACÉN ------------------------------ */
DF.almacen = {
  leer(tipo, clave) {
    try {
      const v = window[tipo].getItem(clave);
      return v ? JSON.parse(v) : null;
    } catch (e) {
      return null;
    }
  },
  guardar(tipo, clave, valor) {
    try {
      window[tipo].setItem(clave, JSON.stringify(valor));
      return true;
    } catch (e) {
      return false;
    }
  },
  borrar(tipo, clave) {
    try {
      window[tipo].removeItem(clave);
    } catch (e) { /* sin acceso al almacenamiento */ }
  },
};

/** Pausa (para simular la red en el modo demostración). */
DF.esperar = (ms) => new Promise((r) => setTimeout(r, ms));

/** Evita repetir una función mientras se escribe. */
DF.retrasar = function (fn, ms) {
  let t;
  return (...a) => {
    clearTimeout(t);
    t = setTimeout(() => fn(...a), ms);
  };
};

/** Copia profunda de datos JSON. */
DF.copia = (v) => (v === undefined ? undefined : JSON.parse(JSON.stringify(v)));

/** Error controlado: mensaje apto para el usuario + campo o tipo. */
class ErrorApi extends Error {
  constructor(mensaje, pista, reintentable) {
    super(mensaje);
    this.name = 'ErrorApi';
    this.pista = pista || null; // nombre del campo, o SESION / PERMISO / CAMBIO_CLAVE / RED…
    this.reintentable = Boolean(reintentable);
  }
}
DF.ErrorApi = ErrorApi;
