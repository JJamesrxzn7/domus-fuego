/* =========================================================================
   Lógica de un campo de formulario, sin React (antes form.campo).
   En la versión HTML cada campo era un objeto con leer/poner/validar
   que manipulaba el DOM. En React el valor vive en el estado del
   formulario como "valor crudo" (lo que muestra el control) y estas
   funciones lo convierten y lo validan:
     prepararCampo(def)   → decide el control, opciones, ayuda y atributos
     crudoDe(p, valor)    → valor de la base → valor del control
     leerCampo(p, crudo)  → valor del control → valor para la API
     validarCampo(p, crudo) → mensaje de error o null (mismas reglas que la base)
   def: n, col, tabla, etiqueta, obligatorio, ayuda, valor, control,
        opciones, filtro, futuro, min, max, soloLectura, textoValor, ancho,
        comoSelect, generar, sinReglas, validar(valor)
   ========================================================================= */
import DF from '../nucleo/index.js';
import { aLocal, FILTROS_FK } from '../logica/registros.js';

const textoOpcion = (n, v) => (/^estado_/.test(n) ? DF.estado(n, v)[0] : (DF.valores[n]?.[v] ?? v));

export function prepararCampo(def) {
  const col = def.col;
  let control = def.control || DF.tipoControl(col);
  const etiqueta = def.etiqueta || DF.etiqueta(def.n);
  const obligatorio = Boolean(def.obligatorio);
  const reglas = DF.reglasColumna(col);
  const formato = DF.formatos[def.n]?.formato;
  let ayuda = def.ayuda || DF.ayudas[def.n] || null;

  let opciones = null;
  if (def.opciones) opciones = Array.isArray(def.opciones) ? def.opciones : Object.entries(def.opciones).map(([v, t]) => ({ v, t }));
  else if (control === 'lista' && reglas.lista) opciones = reglas.lista.map((v) => ({ v, t: textoOpcion(def.n, v) }));

  // Tipo de dibujo: radios (pocas opciones), select, interruptor, clave o entrada de texto.
  let vista = 'entrada';
  if (def.soloLectura) vista = 'lectura';
  else if (opciones && (control === 'lista' || control === 'opciones') && opciones.length <= 4 && !def.comoSelect) vista = 'radios';
  else if (control === 'bool') vista = 'interruptor';
  else if (control === 'fk' || ((control === 'lista' || control === 'opciones') && opciones)) vista = 'select';
  else if (control === 'clave') vista = 'clave';

  if (control === 'textolargo' && formato === 'url') control = 'texto'; // una URL va en una sola línea

  // Atributos de la entrada de texto.
  const atributos = {};
  if (vista === 'entrada') {
    let type = 'text';
    if (control === 'fecha') type = 'date';
    else if (control === 'hora') type = 'time';
    else if (control === 'fechahora') type = 'datetime-local';
    else if (formato === 'correo') type = 'email';
    else if (['celular', 'fijo', 'telefono_reserva'].includes(formato)) type = 'tel';
    else if (formato === 'url') type = 'url';
    if (control !== 'textolargo') atributos.type = type;
    if ((control === 'texto' || control === 'textolargo') && col.largo) atributos.maxLength = col.largo;
    if (control === 'entero') { atributos.inputMode = 'numeric'; atributos.maxLength = 11; }
    if (control === 'decimal') { atributos.inputMode = 'decimal'; atributos.maxLength = (col.precision || 14) + 2; }
    if (['celular', 'fijo', 'cedula', 'ruc_ced'].includes(formato)) atributos.inputMode = 'numeric';
    if (formato === 'codigo') atributos.style = { textTransform: 'uppercase' };
    if (control === 'fecha') {
      const hoy = DF.ahora().fecha;
      if (def.futuro) atributos.min = hoy;
      if (def.min) atributos.min = def.min;
      if (def.max) atributos.max = def.max;
      if (formato === 'nacimiento') atributos.max = hoy;
      atributos.min ??= '1900-01-01';
      atributos.max ??= '2100-12-31';
    }
    if (control === 'hora') atributos.step = 300;

    // Ayuda automática, en palabras simples: rango, decimales y si es dinero.
    if (!ayuda && (control === 'entero' || control === 'decimal')) ayuda = ayudaNumero(def.n, control, reglas, col);
    if (!ayuda && formato === 'celular') ayuda = '10 dígitos, empieza con 09.';
    if (!ayuda && formato === 'fijo') ayuda = '9 dígitos con el código de provincia. Ej.: 022345678.';
    if (!ayuda && formato === 'ruc_ced') ayuda = 'Cédula (10 dígitos) o RUC (13 dígitos).';
    if (!ayuda && formato === 'codigo') ayuda = 'En MAYÚSCULAS, sin espacios.';
  }

  return {
    def, n: def.n, col, control, vista, etiqueta, obligatorio, ayuda, opciones, formato, atributos,
    filtro: def.filtro || FILTROS_FK[`${def.tabla}.${def.n}`] || null,
    soloDe: def.soloDe || null, // { t, col, filtros }: solo las opciones que aparecen en esa tabla
    contador: vista === 'entrada' && (control === 'texto' || control === 'textolargo') && atributos.maxLength > 0,
    numero: vista === 'entrada' && (control === 'entero' || control === 'decimal') ? {
      decimales: control === 'decimal' ? (col?.escala ?? 2) : 0,
      enteros: control === 'decimal' && col?.precision ? col.precision - (col.escala || 0) : 10,
      negativos: !(def.min >= 0) && (reglas.min === null || reglas.min === undefined || reglas.min < 0),
    } : null,
  };
}

/** Ayuda de un campo numérico: "Mayor que 0. Puede llevar decimales, ej. 2.5." */
function ayudaNumero(n, control, r, col) {
  const dinero = /(valor|precio|costo|sueldo|monto|total|subtotal)/.test(n);
  const frases = [];
  if (r.min !== null && r.min !== undefined && !(r.min === 0 && !r.minExcl)) frases.push(r.minExcl ? `Mayor que ${r.min}` : `Desde ${r.min}`);
  if (r.max !== null && r.max !== undefined) frases.push(r.maxExcl ? `menor que ${r.max}` : `hasta ${r.max}`);
  const rango = frases.length ? frases.join(' y ') + '.' : '';
  let forma;
  if (dinero) forma = 'En dólares, ej. 12.50.';
  else if (control === 'entero' || col?.escala === 0) forma = 'Solo números enteros.';
  else forma = 'Puede llevar decimales, ej. 2.5.';
  return [rango && rango[0].toUpperCase() + rango.slice(1), forma].filter(Boolean).join(' ');
}

/** Lo que se escribe en un campo numérico: solo dígitos, un punto decimal
    (la coma se cambia por punto), los decimales y enteros que admite la
    columna y el signo menos solo si se permiten negativos. Lo demás no entra. */
export function filtrarNumero(p, texto) {
  const r = p.numero;
  let t = String(texto ?? '').replace(/\s/g, '').replace(/,/g, '.');
  const negativo = r.negativos && t.startsWith('-');
  t = t.replace(/[^0-9.]/g, '');
  let [ent, ...resto] = t.split('.');
  let dec = resto.join('');
  ent = ent.slice(0, r.enteros);
  if (r.decimales === 0) return (negativo ? '-' : '') + ent;
  dec = dec.slice(0, r.decimales);
  return (negativo ? '-' : '') + ent + (t.includes('.') ? '.' + dec : '');
}

/** Valor de la base → valor que muestra el control. */
export function crudoDe(p, v) {
  if (p.vista === 'lectura') return v;
  if (p.vista === 'interruptor') return v === true || v === 'true';
  if (v === null || v === undefined) return '';
  if (p.vista === 'radios' || p.vista === 'select') return String(v).trim();
  if (p.vista === 'clave') return String(v);
  if (p.control === 'fechahora') return aLocal(v);
  if (p.control === 'fecha') return String(v).slice(0, 10);
  if (p.control === 'hora') return String(v).slice(0, 5);
  return String(v).trim();
}

/** Valor del control → valor que se envía a la API. */
export function leerCampo(p, crudo) {
  if (p.vista === 'lectura') return p.def.valor;
  if (p.vista === 'interruptor') return Boolean(crudo);
  if (p.vista === 'radios' || p.vista === 'select') return crudo || null;
  if (p.vista === 'clave') return crudo;
  if (p.control === 'fechahora' && crudo) return new Date(crudo + ':00-05:00').toISOString();
  if (p.formato === 'codigo') return String(crudo).toUpperCase();
  return crudo;
}

/** Mensaje de error del campo o null. */
export function validarCampo(p, crudo) {
  const def = p.def;
  if (p.vista === 'lectura') return null;
  const v = leerCampo(p, crudo);
  if (p.vista === 'clave') {
    if (!v) return p.obligatorio ? 'Este campo es obligatorio.' : null;
    if (def.sinReglas) return v.length > 72 ? 'Máximo 72 caracteres.' : null;
    return DF.validarClave(v);
  }
  const valorNorm = p.vista === 'interruptor' ? v : DF.normalizar(p.col, v);
  let msg = DF.validarCampo(p.col, valorNorm, { obligatorio: p.obligatorio, futuro: def.futuro });
  if (!msg && p.control === 'fecha' && valorNorm && def.max && valorNorm > def.max) msg = `La fecha máxima es ${DF.fecha(def.max)}.`;
  if (!msg && def.min !== undefined && p.control !== 'fecha' && valorNorm !== null && Number(valorNorm) < def.min) msg = `Debe ser ${def.min} o más.`;
  if (!msg && def.max !== undefined && p.control !== 'fecha' && valorNorm !== null && Number(valorNorm) > def.max) msg = `Debe ser ${def.max} o menos.`;
  if (!msg && def.validar) msg = def.validar(valorNorm);
  return msg;
}
