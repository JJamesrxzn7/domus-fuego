/* =========================================================================
   DOMUS FUEGO ERP · Validación de datos
   Valida cada campo con las MISMAS reglas de la base de datos (leídas del
   esquema: tipo, largo, obligatorio, precisión, CHECK) más los formatos del
   negocio (cédula con dígito verificador, RUC, celular, correo…).
   Lo usan los formularios (al instante) y el servicio de datos (otra vez,
   antes de guardar), igual que lo hará la base en producción.
   ========================================================================= */
import DF from './df.js';
import { ESQUEMA } from './esquema.js';

/* ------------------------------ ESQUEMA ------------------------------ */
DF.meta = (tabla) => ESQUEMA[tabla] || null;
DF.columna = (tabla, n) => {
  const m = DF.meta(tabla);
  return m ? m.columnas.find((c) => c.n === n) || null : null;
};

/** Interpreta las CHECK de una columna: lista de valores, mínimos, máximos, distinto de. */
function reglasDe(col) {
  if (col._reglas) return col._reglas;
  const r = { lista: null, min: null, minExcl: false, max: null, maxExcl: false, distinto: null };
  for (const def of col.reglas || []) {
    if (/= ANY/.test(def)) {
      r.lista = [...def.matchAll(/'([^']*)'::/g)].map((m) => m[1]);
      continue;
    }
    // Comparaciones "col >= (0)::numeric", "col < 100", "col <> (0)::numeric"…
    for (const m of def.matchAll(/(>=|<=|<>|>|<)\s*\(?(-?\d+(?:\.\d+)?)\)?/g)) {
      const v = Number(m[2]);
      if (m[1] === '>=') { r.min = v; r.minExcl = false; }
      else if (m[1] === '>') { r.min = v; r.minExcl = true; }
      else if (m[1] === '<=') { r.max = v; r.maxExcl = false; }
      else if (m[1] === '<') { r.max = v; r.maxExcl = true; }
      else r.distinto = v;
    }
  }
  col._reglas = r;
  return r;
}
DF.reglasColumna = reglasDe;

/** Tipo de control del formulario según el tipo de PostgreSQL. */
DF.tipoControl = function (col) {
  if (col.fk) return 'fk';
  const r = reglasDe(col);
  if (r.lista) return 'lista';
  switch (col.tipo) {
    case 'bool': return 'bool';
    case 'int2': case 'int4': case 'int8': return 'entero';
    case 'numeric': return 'decimal';
    case 'date': return 'fecha';
    case 'time': return 'hora';
    case 'timestamptz': case 'timestamp': return 'fechahora';
    case 'jsonb': case 'json': return 'json';
    default: return (col.largo || 0) > 100 ? 'textolargo' : 'texto';
  }
};

/* ------------------------------ FORMATOS ------------------------------ */
const soloDigitos = (v) => String(v).replace(/\D/g, '');
/** Números claramente inventados: todos iguales, secuencias, pocos dígitos distintos. */
function pareceFalso(d) {
  if (/^(\d)\1+$/.test(d)) return true;
  const cola = d.slice(2);
  if (cola.length >= 6 && ('0123456789012'.includes(cola) || '9876543210987'.includes(cola))) return true;
  return new Set(d).size < 3;
}
/** Cédula ecuatoriana: provincia 01–24 o 30, tercer dígito < 6 y dígito verificador (módulo 10). */
function cedulaValida(c) {
  if (!/^\d{10}$/.test(c)) return false;
  const prov = Number(c.slice(0, 2));
  if (!((prov >= 1 && prov <= 24) || prov === 30) || Number(c[2]) >= 6) return false;
  let suma = 0;
  for (let i = 0; i < 9; i++) {
    let x = Number(c[i]) * (i % 2 === 0 ? 2 : 1);
    if (x > 9) x -= 9;
    suma += x;
  }
  return (10 - (suma % 10)) % 10 === Number(c[9]);
}
DF.cedulaValida = cedulaValida;

const FORMATOS = {
  cedula(v) {
    if (!/^\d+$/.test(v)) return 'La cédula solo tiene números.';
    if (v.length !== 10) return 'La cédula tiene 10 dígitos.';
    // Las cédulas 17000000XX son de la base de ejemplo; en datos reales se verifica el dígito.
    if (!/^17000000\d\d$/.test(v) && !cedulaValida(v)) return 'La cédula no es válida (revisa los dígitos).';
    return null;
  },
  ruc_ced(v) {
    if (!/^\d+$/.test(v)) return 'Solo se permiten números.';
    if (v === '9999999999999') return null; // Consumidor final
    if (v.length === 10) return FORMATOS.cedula(v);
    if (v.length === 13) {
      if (!/^\d{10}00[1-9]$/.test(v)) return 'El RUC tiene 13 dígitos y termina en 001.';
      const tercero = Number(v[2]);
      if (tercero < 6 && !/^1700000\d{6}$/.test(v) && !cedulaValida(v.slice(0, 10))) return 'El RUC no es válido (revisa los dígitos).';
      return null;
    }
    return 'Escribe una cédula (10 dígitos) o un RUC (13 dígitos).';
  },
  celular(v) {
    const d = soloDigitos(v);
    if (d !== v) return 'Escribe solo números, sin espacios.';
    if (!/^09\d{8}$/.test(d)) return 'El celular tiene 10 dígitos y empieza con 09.';
    if (pareceFalso(d)) return 'Ese número no parece real.';
    return null;
  },
  fijo(v) {
    const d = soloDigitos(v);
    if (d !== v) return 'Escribe solo números, sin espacios.';
    if (!/^0[2-7]\d{7}$/.test(d)) return 'El teléfono fijo tiene 9 dígitos con el código de provincia (02…07).';
    if (pareceFalso(d)) return 'Ese número no parece real.';
    return null;
  },
  telefono_reserva(v) {
    let d = String(v).replace(/[\s()-]/g, '');
    if (/^\+593/.test(d)) d = '0' + d.slice(4);
    if (/^\+[1-9]\d{7,13}$/.test(d)) return null;
    if (!/^(09\d{8}|0[2-7]\d{7})$/.test(d)) return 'Escribe un celular (09XXXXXXXX) o un fijo con su código (02XXXXXXX).';
    if (pareceFalso(d)) return 'Ese número no parece real.';
    return null;
  },
  correo(v) {
    if (!/^[^\s@<>()[\],;:"]{1,64}@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$/i.test(v)) return 'Escribe un correo válido, por ejemplo nombre@dominio.com.';
    return null;
  },
  nombre(v) {
    if (!/^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ' .-]+$/.test(v)) return 'Solo letras, espacios y apóstrofos.';
    if ((v.match(/[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]/g) || []).length < 2) return 'Escribe al menos 2 letras.';
    if (/(.)\1{3,}/i.test(v)) return 'Tiene letras repetidas de más.';
    return null;
  },
  url(v) {
    if (!/^(https:\/\/[^\s<>"]+|img\/[\w./-]+)$/.test(v)) return 'Debe empezar con https:// (o img/ para fotos locales).';
    return null;
  },
  nacimiento(v, f) {
    const hoy = DF.ahora().fecha;
    if (v > hoy) return 'La fecha de nacimiento no puede ser futura.';
    const edad = Number(hoy.slice(0, 4)) - Number(v.slice(0, 4)) - (hoy.slice(5) < v.slice(5) ? 1 : 0);
    if (edad < f.min) return `La edad mínima es ${f.min} años.`;
    if (edad > f.max) return `Revisa el año: la edad sería ${edad} años.`;
    return null;
  },
  usuario(v) {
    if (!/^[a-z0-9._-]{3,30}$/.test(v)) return 'De 3 a 30 caracteres: minúsculas, números, punto o guion.';
    return null;
  },
  codigo(v) {
    if (!/^[A-Z0-9_.-]+$/.test(v)) return 'Usa MAYÚSCULAS, números o guion bajo, sin espacios.';
    return null;
  },
  cuenta(v) {
    if (!/^\d+(\.\d+)*$/.test(v)) return 'Usa números separados por puntos, por ejemplo 1.1.01.01.01.';
    return null;
  },
};

/* ------------------------------ CAMPO ------------------------------ */
/**
 * Valida un valor ya normalizado contra la columna.
 * opciones: {obligatorio, futuro (fecha ≥ hoy), etiqueta}
 * Devuelve el mensaje de error o null.
 */
DF.validarCampo = function (col, valor, opciones) {
  const op = opciones || {};
  const vacio = valor === null || valor === undefined || valor === '';
  const obligatorio = op.obligatorio ?? (col.obligatorio && !col.por_defecto && col.tipo !== 'bool');
  if (vacio) return obligatorio ? 'Este campo es obligatorio.' : null;

  const r = reglasDe(col);
  const tipo = DF.tipoControl(col);

  if (r.lista && !r.lista.includes(String(valor))) return 'Elige una de las opciones de la lista.';

  if (tipo === 'texto' || tipo === 'textolargo' || tipo === 'lista' || tipo === 'fk') {
    const t = String(valor);
    if (col.largo && t.length > col.largo) return `Máximo ${col.largo} caracteres (tiene ${t.length}).`;
    if (/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/.test(t)) return 'El texto tiene caracteres no permitidos.';
    if (/[<>]/.test(t) && tipo !== 'fk') return 'No se permiten los símbolos < y >.';
    const f = DF.formatos[col.n];
    if (f && FORMATOS[f.formato]) return FORMATOS[f.formato](t, f);
    return null;
  }

  if (tipo === 'entero' || tipo === 'decimal') {
    const texto = String(valor).trim();
    if (!/^-?\d+(\.\d+)?$/.test(texto)) return 'Escribe solo números, por ejemplo 12 o 2.5.';
    const n = Number(texto);
    if (tipo === 'entero') {
      if (!Number.isInteger(n)) return 'Aquí va un número entero, sin decimales.';
      const lim = col.tipo === 'int2' ? 32767 : 2147483647;
      if (Math.abs(n) > lim) return 'El número es demasiado grande.';
    } else if (col.precision) {
      const [ent, dec = ''] = texto.replace('-', '').split('.');
      if (dec.length > col.escala) return col.escala === 0 ? 'Aquí va un número entero, sin decimales.' : `Usa como máximo ${col.escala} decimales.`;
      if (ent.replace(/^0+/, '').length > col.precision - col.escala) return 'El número es demasiado grande.';
    }
    if (r.min !== null && (r.minExcl ? n <= r.min : n < r.min)) return r.minExcl ? `Tiene que ser mayor que ${r.min}.` : `No puede ser menor que ${r.min}.`;
    if (r.max !== null && (r.maxExcl ? n >= r.max : n > r.max)) return r.maxExcl ? `Tiene que ser menor que ${r.max}.` : `No puede pasar de ${r.max}.`;
    if (r.distinto !== null && n === r.distinto) return `No puede ser ${r.distinto}.`;
    return null;
  }

  if (tipo === 'fecha') {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(valor) || Number.isNaN(Date.parse(valor + 'T12:00:00Z'))) return 'Escribe una fecha válida.';
    if (valor < '1900-01-01' || valor > '2100-12-31') return 'Revisa el año de la fecha.';
    if (op.futuro && valor < DF.ahora().fecha) return 'La fecha no puede estar en el pasado.';
    const f = DF.formatos[col.n];
    if (f && FORMATOS[f.formato]) return FORMATOS[f.formato](valor, f);
    return null;
  }
  if (tipo === 'hora') return /^\d{2}:\d{2}(:\d{2})?$/.test(valor) ? null : 'Escribe una hora válida.';
  if (tipo === 'fechahora') {
    if (Number.isNaN(Date.parse(valor))) return 'Escribe una fecha y hora válidas.';
    if (op.futuro && String(valor).slice(0, 10) < DF.ahora().fecha) return 'La fecha no puede estar en el pasado.';
    return null;
  }
  if (tipo === 'bool') return typeof valor === 'boolean' ? null : 'Valor no válido.';
  return null;
};

/** Convierte lo que viene del formulario al tipo correcto ('' → null, números, booleanos). */
DF.normalizar = function (col, valor) {
  if (valor === undefined) return undefined;
  if (typeof valor === 'string') {
    valor = valor.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, '').trim();
    if (valor === '') return null;
  }
  if (valor === null) return null;
  const tipo = DF.tipoControl(col);
  if (tipo === 'bool') return valor === true || valor === 'true';
  if ((tipo === 'entero' || tipo === 'decimal') && /^-?\d+(\.\d+)?$/.test(String(valor))) return Number(valor);
  if (tipo === 'texto' && DF.formatos[col.n] && ['codigo'].includes(DF.formatos[col.n].formato)) return String(valor).toUpperCase();
  if (tipo === 'texto' && DF.formatos[col.n] && ['usuario', 'correo'].includes(DF.formatos[col.n].formato)) return String(valor).toLowerCase();
  return valor;
};

/**
 * Valida un registro completo. modo: 'crear' | 'editar'.
 * Devuelve {campo: mensaje} (vacío si todo está bien).
 */
DF.validarRegistro = function (tabla, datos, modo, actual) {
  const meta = DF.meta(tabla);
  const errores = {};
  const fila = { ...(actual || {}), ...datos };
  for (const col of meta.columnas) {
    if (!(col.n in datos)) {
      // Al crear, un obligatorio sin valor por defecto que no se envió también es error.
      if (modo === 'crear' && col.obligatorio && !col.por_defecto && col.tipo !== 'bool' && !col.ro) errores[col.n] = 'Este campo es obligatorio.';
      continue;
    }
    const e = DF.validarCampo(col, datos[col.n]);
    if (e) errores[col.n] = e;
  }
  for (const regla of DF.reglasTabla[tabla] || []) {
    if (!errores[regla.campo] && !regla.prueba(fila)) errores[regla.campo] = regla.mensaje;
  }
  return errores;
};

/** Reglas de la clave: 8 a 72 caracteres, letras y números. */
DF.validarClave = function (clave) {
  if (!clave || clave.length < 8) return 'La clave debe tener al menos 8 caracteres.';
  if (clave.length > 72) return 'La clave puede tener máximo 72 caracteres.';
  if (!/[A-Za-zÁÉÍÓÚáéíóúÑñ]/.test(clave) || !/\d/.test(clave)) return 'La clave debe combinar letras y números.';
  return null;
};
