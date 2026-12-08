/* =========================================================================
   Funciones puras sobre tablas y registros (sin React).
   Vienen de ui.js, vistas.js y formularios.js de la versión HTML:
   rutas, nombre legible de un registro, permisos por fila, formato de
   valores, clave temporal y caché de opciones de listas.
   Las que dependen del rol reciben `app` (el contexto de la sesión).
   ========================================================================= */
import DF from '../nucleo/index.js';

/* ------------------------------ ESQUEMA ------------------------------ */
export const meta = (t) => DF.meta(t);
export const colEstado = (t) => meta(t).columnas.find((c) => c.n.startsWith('estado_'))?.n || null;
export const pkSimple = (t) => meta(t).pk.length === 1;
export const mayus = (s) => String(s || '').charAt(0).toUpperCase() + String(s || '').slice(1);

/* ------------------------------ RUTAS ------------------------------ */
export const moduloDe = (t) => DF.modulos.find((m) => DF.todasDe(m).includes(t)) || null;
export const rutaLista = (t) => `/${moduloDe(t)?.id || 'x'}/${t}`;
export const rutaFicha = (t, id) => `${rutaLista(t)}/${encodeURIComponent(String(id).trim())}`;

/** Texto que identifica a un registro (nombre, código…). */
export function nombreRegistro(t, fila) {
  const m = meta(t);
  const partes = (m.et || []).map((c) => fila[c]).filter((v) => v !== null && v !== undefined && v !== '');
  if (t === 'empleados') return `${fila.emp_nombre1} ${fila.emp_apellido1}`;
  if (t === 'cargas') return `${fila.car_nombre1} ${fila.car_apellido1}`;
  if (partes.length) return partes.map((v) => String(v).trim()).join(' · ');
  return m.pk.map((c) => String(fila[c] ?? '').trim()).join(' / ');
}

/* ------------------------------ PERMISOS POR FILA ------------------------------ */
/** Un documento aprobado, cerrado o anulado no se toca: ni él ni sus líneas.
 *  Si la tabla es línea de un documento (meta.padre), el documento debe seguir abierto;
 *  sin la fila del documento a la mano (lista suelta de líneas) no se ofrece modificar. */
export function documentoAbierto(t, filaPadre, tPadre) {
  const m = meta(t);
  const reglas = [];
  if (m.padre) reglas.push(m.padre);
  else if (tPadre && meta(tPadre).cond) reglas.push({ t: tPadre, ...meta(tPadre).cond });
  for (const r of reglas) {
    if (!filaPadre || (tPadre && tPadre !== r.t)) return false;
    if (!r.val.includes(String(filaPadre[r.col] ?? '').trim())) return false;
  }
  return true;
}

export function puedeEditar(app, t, fila, filaPadre, tPadre) {
  const m = meta(t);
  if (!m.u || !app.puedeEscribir(t)) return false;
  if (!documentoAbierto(t, filaPadre, tPadre)) return false;
  if (m.cond && !m.cond.val.includes(fila[m.cond.col])) return false;
  return true;
}
export function puedeBorrar(app, t, fila, filaPadre, tPadre) {
  const m = meta(t);
  if (!m.d || !app.puedeEscribir(t)) return false;
  if (!documentoAbierto(t, filaPadre, tPadre)) return false;
  if (m.d === 'est') return fila[colEstado(t)] === 'ACT';
  if (t === 'proxfac') return String(fila.estado_pxf).trim() === 'ABI'; // lo ya enviado se quita cancelando su comanda
  return true;
}
/** Acciones de proceso disponibles para una fila del documento (según su estado). */
export function accionesDe(app, t, fila, filtro) {
  return Object.entries(DF.accionesUI)
    .filter(([n, a]) => a.tabla === t && !a.crea && app.puedeAccion(n) && filtro(a))
    .filter(([, a]) => !a.en || a.en.includes(String(fila[colEstado(t)] ?? '').trim()));
}

/** Las etiquetas de un listado vienen por columna; para una fila basta con las suyas. */
export function aplanar(etiquetas, fila) {
  const r = {};
  for (const [c, mapa] of Object.entries(etiquetas || {})) {
    const k = String(fila[c] ?? '').trim();
    if (mapa[k]) r[c] = { [k]: mapa[k] };
  }
  return r;
}

/** Texto del estado actual para la barra de proceso. */
export function textoEstado(t, fila) {
  const ce = colEstado(t);
  const e = ce ? String(fila[ce] ?? '').trim() : null;
  const m = meta(t);
  if (!e) return 'Puedes editar este registro.';
  const nombre = (DF.estados[e] || [e])[0].toLowerCase();
  if (m.cond && !m.cond.val.includes(e)) return `Estado: ${nombre}. El registro ya no se puede modificar.`;
  if (t === 'facturas' && e === 'ABI') return 'Cuenta abierta: agrega productos, envíalos a cocina/barra y cobra al final.';
  if (['ABI', 'PEN'].includes(e) && DF.tablas[t].detalle) return `Estado: ${nombre}. Completa las líneas y luego apruébalo o anúlalo.`;
  return `Estado: ${nombre}.`;
}

/** Columnas de la tabla hija que apuntan al registro padre: [[colHija, colPadre]]. */
export function enlaceHijo(padre, hija) {
  const mh = meta(hija);
  if (mh.padre && mh.padre.t === padre) return Object.entries(mh.padre.fk);
  const c = mh.columnas.find((x) => x.fk && x.fk.t === padre);
  return c ? [[c.n, c.fk.c]] : [];
}

/* ------------------------------ VALORES ------------------------------ */
const MONEDA = /(precio|costo|total|subtotal|_iva$|fac_descuento|valor$|_valor|sueldo|bonificaciones|pxe_descuentos|neto|presupuesto|montomax|extra|debe$|haber$|cue_(debe|haber)\d\d)/;
export function claseNumero(n) {
  if (/merma|cli_descuento/.test(n)) return 'porcentaje';
  if (n === 'cat_food_cost_objetivo') return 'proporcion';
  if (n === 'factor_conversion') return 'numero';
  if (MONEDA.test(n)) return 'moneda';
  return 'numero';
}

/** Texto legible de un valor de lista (CHECK) o estado. */
export function textoLista(col, v) {
  if (v === null || v === undefined || v === '') return '—';
  const c = String(v).trim();
  if (/^estado_/.test(col)) return DF.estado(col, c)[0];
  return DF.valores[col]?.[c] ?? c;
}

/** Nombre de una tabla para mostrar (acepta el nombre en mayúsculas de la bitácora). */
export const nombreTabla = (t) => DF.tablas[String(t || '').toLowerCase()]?.t || t || '—';

export function esNumerico(tabla, n) {
  const c = DF.columna(tabla, n);
  return Boolean(c && ['numeric', 'int2', 'int4', 'int8'].includes(c.tipo) && !c.fk);
}

/**
 * Valor formateado como TEXTO (para CSV, títulos y enlaces). El componente
 * <Valor> usa esta misma función y solo cambia el estado y los booleanos.
 * etiquetas: {col: {valor: 'texto legible'}} que entrega la API para las claves foráneas.
 */
export function textoValor(tabla, n, v, etiquetas) {
  const col = DF.columna(tabla, n);
  if (v === null || v === undefined || v === '') return '—';
  if (/^estado_/.test(n)) return textoLista(n, v);
  if (!col) return String(v);
  if (col.fk) return etiquetas?.[n]?.[String(v).trim()] || String(v).trim();
  if (n === 'log_tablaafectada') return nombreTabla(v);
  if (DF.valores[n]) return textoLista(n, v);
  switch (col.tipo) {
    case 'bool': return v ? 'Sí' : 'No';
    case 'date': return DF.fecha(String(v).slice(0, 10)); // fecha de calendario: sin pasar por la zona horaria
    case 'time': return DF.hora(v);
    case 'timestamptz': case 'timestamp': return DF.fechaHora(v);
    case 'jsonb': case 'json': return 'Ver detalle';
    case 'numeric': case 'int2': case 'int4': case 'int8': {
      const clase = claseNumero(n);
      if (clase === 'moneda') return DF.moneda(v);
      if (clase === 'porcentaje') return DF.numero(v, 2) + ' %';
      if (clase === 'proporcion') return DF.numero(Number(v) * 100, 1) + ' %';
      return DF.numero(v);
    }
    default: return String(v).trim();
  }
}

/** Iniciales para el avatar. */
export const iniciales = (nombre) => String(nombre || '?').split(/\s+/).filter(Boolean).slice(0, 2).map((p) => p[0].toUpperCase()).join('');

/** "CAJERO_JEFE" → "Cajero jefe" */
export const textoRol = (r) => r.charAt(0) + r.slice(1).toLowerCase().replace(/_/g, ' ');

/* ------------------------------ ÍCONOS ------------------------------ */
const ICONOS_TABLA = {
  facturas: 'receipt', comandas: 'chef-hat', reservas: 'calendar', clientes: 'users', productos_menu: 'utensils', insumos: 'boxes',
  lotes_insumos: 'layers', movimientos_inventario: 'history', ajustes: 'sliders-horizontal', producciones: 'flame', compras: 'truck',
  recepciones: 'package-check', proveedores: 'building-2', empleados: 'users', pagos: 'wallet', asientos: 'notebook-pen', cuentas: 'book-open',
  bancos: 'landmark', usuarios: 'user-cog', roles: 'shield', log_auditoria: 'history', parametros: 'settings', categorias: 'tag', ciudades: 'map-pin',
  unidades_medida: 'scale', centros_costos: 'building-2', permisos: 'key-round', departamentos: 'briefcase', cargos: 'briefcase',
};
export const iconoTabla = (t) => ICONOS_TABLA[t] || 'file-text';

/* ------------------------------ FORMULARIOS ------------------------------ */
/** Columnas que el usuario no escribe (las llena la base). */
export const esRo = (m, n) => n === 'user_id' || (m.ro || []).includes(n) || (m.rx && new RegExp(m.rx).test(n));

/** Valor por defecto literal de una columna (para precargar al crear). */
export function defectoLiteral(col) {
  const d = col.defecto;
  if (!d) return null;
  if (d === 'true' || d === 'false') return d === 'true';
  const lit = /^'([^']*)'/.exec(d);
  if (lit) return lit[1];
  if (/^-?\d+(\.\d+)?$/.test(d)) return d;
  if (d === 'CURRENT_DATE') return DF.ahora().fecha;
  return null;
}

/** Clave temporal legible: 3 sílabas + 2 dígitos + 1 sílaba (ej. Faroli47ma). */
export function generarClave() {
  const cons = 'bcdfgjklmnprstvz', voc = 'aeiou';
  const r = (n) => { const a = new Uint32Array(1); crypto.getRandomValues(a); return a[0] % n; };
  const silaba = () => cons[r(cons.length)] + voc[r(voc.length)];
  let s = silaba() + silaba() + silaba();
  s = s[0].toUpperCase() + s.slice(1);
  return s + String(10 + r(90)) + silaba();
}

/** ISO → valor de <input type="datetime-local"> en hora de Quito. */
export function aLocal(v) {
  if (!v) return '';
  const d = new Date(v);
  if (Number.isNaN(d.getTime())) return '';
  const p = Object.fromEntries(new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Guayaquil', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).formatToParts(d).map((x) => [x.type, x.value]));
  return `${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}`;
}

/* Filtros de las listas de claves foráneas (solo opciones que tienen sentido). */
export const FILTROS_FK = {
  'productos_menu.id_categoria': { cat_tipo: 'MEN' },
  'insumos.id_categoria': { cat_tipo: 'INS' },
  'recetas_subreceta.id_subreceta': { ins_es_subreceta: true },
  'producciones.id_insumo': { ins_es_subreceta: true },
  'ctaxasi.id_cuenta': { cue_es_detalle: true },
};

/* Listas que dependen de otro campo del mismo formulario (clave: "tabla.columna").
   Reciben los valores actuales y devuelven { clave, vacio?, cargar() → [{ v, t }] }:
   al cambiar la clave la lista se vuelve a cargar. */
export const OPCIONES_SEGUN = {
  // Se compra en la unidad base del insumo o en una que tenga conversión (no tocino en mililitros).
  'insxoc.id_um_compra': (v) => unidadesDelInsumo(v.id_insumo, true),
  // Una conversión siempre termina en la unidad base del insumo.
  'conversiones_um.id_um_destino': (v) => unidadesDelInsumo(v.id_insumo, false),
  // Origen: ni la unidad base ni una de otro tipo (lo sólido no se convierte desde mililitros).
  'conversiones_um.id_um_origen': (v) => origenesDelInsumo(v.id_insumo),
};

/* Ajustes de un campo numérico según otros campos (clave: "tabla.columna").
   Devuelven { clave, cargar() → { decimales?, ayuda? } }: por ejemplo, en
   kilos se aceptan decimales y en cajas o botellas solo enteros. */
export const AJUSTES_SEGUN = {
  'insxoc.ixo_cantidad': (v) => cantidadSegun(v.id_um_compra, v.id_insumo, 'Cuánto vas a pedir'),
  'insxrec.ixr_qty_recibida': (v) => cantidadSegun(v.id_um_compra, v.id_insumo, 'Cuánto llegó'),
  'insxoc.ixo_valor': (v) => ({
    clave: `${v.id_insumo}|${v.id_um_compra}`,
    async cargar() {
      const u = await unidadDe(v.id_um_compra, v.id_insumo);
      return { ayuda: `Lo que cobra el proveedor por cada ${u ? u.nombre : 'unidad'}, en dólares. Ej.: 12.50` };
    },
  }),
};

/** Nombre y tipo de la unidad elegida (o de la unidad base del insumo si no se eligió). */
async function unidadDe(idUm, idInsumo) {
  let um = idUm ? String(idUm).trim() : '';
  if (!um && idInsumo) um = String((await DF.api.obtener('insumos', { id_insumo: idInsumo })).fila.id_um_base).trim();
  if (!um) return null;
  const u = (await todas('unidades_medida')).filas.find((x) => String(x.id_unidad_medida).trim() === um);
  return u ? { nombre: u.um_descripcion.toLowerCase(), entera: ['UNIDAD', 'EMPAQUE'].includes(u.um_tipo) } : null;
}
function cantidadSegun(idUm, idInsumo, texto) {
  if (!idUm && !idInsumo) return { clave: '', cargar: async () => ({ ayuda: `${texto}. Elige primero el insumo.` }) };
  return {
    clave: `${idInsumo}|${idUm}`,
    async cargar() {
      const u = await unidadDe(idUm, idInsumo);
      if (!u) return {};
      return u.entera
        ? { decimales: 0, ayuda: `${texto}, en ${plural(u.nombre)}. Solo números enteros, ej. 3.` }
        : { decimales: 2, ayuda: `${texto}, en ${plural(u.nombre)}. Puede llevar decimales, ej. 2.5.` };
    },
  };
}

const OPUESTO = { MASA: 'VOLUMEN', VOLUMEN: 'MASA' };
function origenesDelInsumo(idInsumo) {
  if (!idInsumo) return { clave: '', vacio: 'Elige primero el insumo', cargar: async () => [] };
  return {
    clave: idInsumo + '+origen',
    async cargar() {
      const [ins, ums] = await Promise.all([DF.api.obtener('insumos', { id_insumo: idInsumo }), todas('unidades_medida')]);
      const base = String(ins.fila.id_um_base).trim();
      const tipoBase = ums.filas.find((u) => String(u.id_unidad_medida).trim() === base)?.um_tipo;
      return ums.filas
        .filter((u) => String(u.id_unidad_medida).trim() !== base && u.um_tipo !== OPUESTO[tipoBase])
        .sort((a, b) => a.um_descripcion.localeCompare(b.um_descripcion))
        .map((u) => ({ v: String(u.id_unidad_medida).trim(), t: u.um_descripcion }));
    },
  };
}

const plural = (t) => (/[aeiou]$/i.test(t) ? t + 's' : t + 'es');
const cifra = (n) => Number(n).toLocaleString('es-EC', { maximumFractionDigits: 2 });
function unidadesDelInsumo(idInsumo, conConversiones) {
  if (!idInsumo) return { clave: '', vacio: 'Elige primero el insumo', cargar: async () => [] };
  return {
    clave: idInsumo + (conConversiones ? '+conv' : ''),
    async cargar() {
      const [ins, ums, conv] = await Promise.all([
        DF.api.obtener('insumos', { id_insumo: idInsumo }),
        opcionesFk('unidades_medida'),
        conConversiones ? todas('conversiones_um', { id_insumo: idInsumo }) : { filas: [] },
      ]);
      const nombre = (id) => ums.find((u) => String(u.v).trim() === String(id).trim())?.t || String(id).trim();
      const base = String(ins.fila.id_um_base).trim();
      const baseTexto = nombre(base);
      return [
        { v: base, t: `${baseTexto} (unidad base)` },
        ...conv.filas
          .filter((c) => String(c.id_um_destino).trim() === base)
          .map((c) => ({ v: String(c.id_um_origen).trim(), t: `${nombre(c.id_um_origen)} (${cifra(c.factor_conversion)} ${(Number(c.factor_conversion) === 1 ? baseTexto : plural(baseTexto)).toLowerCase()})` })),
      ];
    },
  };
}

/* Caché de opciones de claves foráneas: se comparte entre formularios y se limpia al guardar. */
const cacheOpciones = new Map();
export const limpiarCache = () => cacheOpciones.clear();
export function opcionesFk(tabla, filtro) {
  const clave = tabla + JSON.stringify(filtro || {});
  if (!cacheOpciones.has(clave)) {
    const p = DF.api.opciones(tabla, '', filtro || null).catch((e) => { cacheOpciones.delete(clave); throw e; });
    cacheOpciones.set(clave, p);
  }
  return cacheOpciones.get(clave);
}

/** Lee todas las filas de una tabla (hasta 1 000) para los formularios especiales. */
export async function todas(tabla, filtros) {
  const r = await DF.api.listar(tabla, { filtros: filtros || {}, limite: 100 });
  let filas = r.filas;
  for (let p = 2; (p - 1) * 100 < r.total && p <= 10; p++) filas = filas.concat((await DF.api.listar(tabla, { filtros, limite: 100, pagina: p })).filas);
  return { filas, etiquetas: r.etiquetas };
}
