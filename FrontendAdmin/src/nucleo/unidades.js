/* =========================================================================
   Unidades de los insumos para mostrar cantidades y costos legibles.
   La base guarda todo en la unidad base del insumo (gramo, mililitro o
   unidad). Así "40" se ve como "40 g" y un costo de 0.024 por gramo se ve
   como "$24,00 / kg", que es como se compra y se piensa en la cocina.
   ========================================================================= */
import { useEffect, useState } from 'react';
import DF from './index.js';

/* Columnas que son cantidades o costos en la unidad base de un insumo.
   'fila' = la fila trae id_um_base (tabla insumos); 'insumo' = se busca
   la unidad del id_insumo de la fila; 'compra' = id_um_compra de la fila
   (si está vacía, la unidad base del insumo). */
const CANTIDADES = {
  rec_cantidad: 'insumo', mxi_cantidad: 'insumo', rsu_cantidad: 'insumo', lot_qty_inicial: 'insumo',
  lot_qty_disponible: 'insumo', mov_cantidad: 'insumo', ixa_cantidad: 'insumo', prd_cantidad: 'insumo',
  ins_stock_actual: 'fila', ins_stock_minimo: 'fila',
  // Pedidos y recepciones van en la unidad de compra de la línea (kg, cajas…), no en la base.
  ixo_cantidad: 'compra', ixr_cantidad: 'compra', ixr_qty_recibida: 'compra',
};
const COSTOS = { ins_costo_promedio: 'fila', lot_costo_unitario: 'insumo', mov_costo_unitario: 'insumo' };
/** Columnas de desperdicio y la cantidad a la que se aplican. */
const DESPERDICIO = { rec_porcentaje_merma: 'rec_cantidad', mxi_porcentaje_merma: 'mxi_cantidad', rsu_porcentaje_merma: 'rsu_cantidad' };

let mapa = null;
let promesa = null;
const oyentes = new Set();

/** Carga una vez el mapa id_insumo → unidad base (todas las páginas). */
function cargar() {
  if (promesa) return promesa;
  promesa = (async () => {
    const m = {};
    for (let pagina = 1; pagina < 50; pagina++) {
      const r = await DF.api.listar('insumos', { limite: 100, pagina });
      r.filas.forEach((f) => { m[String(f.id_insumo).trim()] = String(f.id_um_base).trim(); });
      if (pagina * 100 >= r.total) break;
    }
    mapa = m;
    oyentes.forEach((f) => f());
  })().catch(() => { promesa = null; }); // sin permiso o sin red: se muestran los números solos
  return promesa;
}

/** Olvida el mapa (al crear o editar insumos, o al cerrar sesión). */
export function olvidarUnidades() { mapa = null; promesa = null; }

/** Gancho: devuelve el mapa (o null mientras carga) y vuelve a pintar al llegar. */
export function useUnidades(activo) {
  const [, setVersion] = useState(0);
  useEffect(() => {
    if (!activo || mapa) return undefined;
    const avisar = () => setVersion((v) => v + 1);
    oyentes.add(avisar);
    cargar();
    return () => { oyentes.delete(avisar); };
  }, [activo]);
  return mapa;
}

/** ¿Esta columna necesita la unidad del insumo? */
export const usaUnidad = (n) => n in CANTIDADES || n in COSTOS || n in DESPERDICIO;

function unidadDe(n, fila, m) {
  const fuente = CANTIDADES[n] || COSTOS[n] || (DESPERDICIO[n] && 'insumo');
  if (!fila) return null;
  if (fuente === 'fila') return fila.id_um_base ? String(fila.id_um_base).trim() : null;
  if (fuente === 'compra' && fila.id_um_compra) return String(fila.id_um_compra).trim();
  return m && fila.id_insumo ? m[String(fila.id_insumo).trim()] || null : null;
}

/** Unidades de compra: abreviatura, o [singular, plural]. */
const UNIDADES_COMPRA = {
  KG: ['kg'], LB: ['lb'], LT: ['L'], GAL: ['galón', 'galones'],
  BOT: ['botella', 'botellas'], CAJ: ['caja', 'cajas'], PAQ: ['paquete', 'paquetes'],
};

/** 40 g · 1,5 kg · 60 ml · 10 L · 12 unid. · 2,5 kg · 3 cajas */
export function textoCantidad(v, um) {
  const x = Number(v);
  if (!Number.isFinite(x)) return '—';
  if (um === 'GR') return Math.abs(x) >= 1000 ? `${DF.numero(x / 1000, 2)} kg` : `${DF.numero(x, 1)} g`;
  if (um === 'ML') return Math.abs(x) >= 1000 ? `${DF.numero(x / 1000, 2)} L` : `${DF.numero(x, 1)} ml`;
  if (um === 'UNI') return `${DF.numero(x, 2)} unid.`;
  const n = UNIDADES_COMPRA[um];
  if (n) return `${DF.numero(x, 2)} ${Math.abs(x) === 1 || n.length === 1 ? n[0] : n[1]}`;
  return um ? `${DF.numero(x, 2)} ${um.toLowerCase()}` : DF.numero(x);
}

/** Costo por gramo → "$24,00 / kg"; por ml → "/ L"; por unidad → "/ unid." */
export function textoCosto(v, um) {
  const x = Number(v);
  if (!Number.isFinite(x)) return '—';
  if (um === 'GR') return `${DF.moneda(x * 1000)} / kg`;
  if (um === 'ML') return `${DF.moneda(x * 1000)} / L`;
  if (um === 'UNI') return `${DF.moneda(x)} / unid.`;
  return DF.moneda(x);
}

/**
 * Texto con unidad para una columna, o null si no aplica (o aún no se conoce
 * la unidad). El desperdicio muestra también cuánto sale de bodega:
 * "10 % · salen 44 g".
 */
export function textoConUnidad(n, v, fila, m) {
  if (v === null || v === undefined || v === '') return null;
  const um = unidadDe(n, fila, m);
  if (n in CANTIDADES) return um ? textoCantidad(v, um) : null;
  if (n in COSTOS) return um ? textoCosto(v, um) : null;
  if (n in DESPERDICIO) {
    const pct = Number(v);
    const base = Number(fila?.[DESPERDICIO[n]]);
    if (!pct) return 'Sin desperdicio';
    if (!um || !Number.isFinite(base)) return `${DF.numero(pct, 1)} %`;
    return `${DF.numero(pct, 1)} % · salen ${textoCantidad(base * (1 + pct / 100), um)}`;
  }
  return null;
}
