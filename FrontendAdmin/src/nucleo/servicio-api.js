/* =========================================================================
   DOMUS FUEGO ERP · Conexión con la API real (Node + Prisma + PostgreSQL)
   Mismo contrato DF.api.* que el servicio de demostración: el resto de la
   interfaz no cambia. Se carga cuando CONFIG.modo = 'api' (nucleo/api.js).
   - El token JWT se guarda en sessionStorage (se borra al cerrar la pestaña).
   - Todas las reglas, permisos y procesos los aplica la API y la base; aquí
     solo se traducen las peticiones y las respuestas.
   ========================================================================= */
import DF from './df.js';
import CONFIG from './config.js';
import { ESQUEMA, ACCIONES_BD } from './esquema.js';

const URL_API = String(CONFIG.api.url).replace(/\/+$/, '');
const CLAVE_SESION = 'domus-erp-sesion';
const ESQ = ESQUEMA;
const ACCIONES = ACCIONES_BD;

const ruta = (tabla) => '/' + tabla.replace(/_/g, '-');
const leerSesion = () => DF.almacen.leer('sessionStorage', CLAVE_SESION);
const token = () => leerSesion()?.token || null;
let ultimaPeticion = 0; // ms de la última petición con token (para mantener viva la sesión)

/* ------------------------------ PETICIONES ------------------------------ */
function errorDesde(respuesta, estado) {
  const e = respuesta?.error || {};
  let pista = e.campo || null;
  if (estado === 401 || e.codigo === 'SESION') pista = 'SESION';
  else if (e.codigo === 'CAMBIO_CLAVE' || e.codigo === 'PERMISO') pista = e.codigo;
  const err = new DF.ErrorApi(e.mensaje || 'Ocurrió un error inesperado. Intenta de nuevo.', pista, estado >= 500);
  if (Array.isArray(e.errores) && e.errores.length) {
    err.errores = Object.fromEntries(e.errores.map((x) => [x.campo, x.mensaje]));
  }
  if (Number.isInteger(e.intentos_restantes)) err.intentosRestantes = e.intentos_restantes;
  if (estado === 401) DF.almacen.borrar('sessionStorage', CLAVE_SESION);
  return err;
}

/**
 * Única puerta hacia la API: agrega el token, convierte a JSON y traduce
 * los errores a DF.ErrorApi (pista = campo, SESION, PERMISO, CAMBIO_CLAVE, RED).
 */
async function pedir(metodo, camino, { cuerpo, consulta, sinToken } = {}) {
  const url = new URL(URL_API + camino);
  for (const [k, v] of Object.entries(consulta || {})) {
    if (v === undefined || v === null || v === '') continue;
    url.searchParams.set(k, Array.isArray(v) ? v.join(',') : String(v));
  }
  const cabeceras = { Accept: 'application/json' };
  if (cuerpo !== undefined) cabeceras['Content-Type'] = 'application/json';
  if (!sinToken && token()) {
    cabeceras.Authorization = `Bearer ${token()}`;
    ultimaPeticion = Date.now();
  }
  let r;
  try {
    r = await fetch(url, { method: metodo, headers: cabeceras, body: cuerpo !== undefined ? JSON.stringify(cuerpo) : undefined, cache: 'no-store' });
  } catch (e) {
    throw new DF.ErrorApi('No se pudo conectar con el servidor. Revisa tu conexión e intenta de nuevo.', 'RED', true);
  }
  let json = null;
  try { json = await r.json(); } catch (e) { /* respuesta sin cuerpo */ }
  if (!r.ok || json?.ok === false) throw errorDesde(json, r.status);
  return json || { ok: true };
}

/** Quita del objeto los valores vacíos (la API los trata como "no enviado"). */
function limpio(datos) {
  const salida = {};
  for (const [k, v] of Object.entries(datos || {})) {
    if (v === undefined) continue;
    salida[k] = typeof v === 'string' ? (v.trim() === '' ? null : v.trim()) : v;
  }
  return salida;
}

const caminoRegistro = (tabla, clave) => ruta(tabla) + ESQ[tabla].pk.map((c) => '/' + encodeURIComponent(String(clave[c]).trim())).join('');

/* --------------------------- PERFIL Y PERMISOS --------------------------- */
let perfilCache = null; // { usuario, permisos }

async function cargarPerfil() {
  const r = await pedir('GET', '/auth/perfil');
  perfilCache = r.datos;
  return perfilCache;
}

function tiene(modulo, accion) {
  if (!perfilCache) return false;
  if (perfilCache.usuario.es_admin) return true;
  return (perfilCache.permisos[modulo] || []).includes(accion);
}

/* ------------------------ PROCESOS → RUTAS DE LA API ------------------------ */
// nombre: [tabla, segmento] · segmento null = POST /api/<tabla> (crea el documento)
const RUTAS_ACCION = {
  compra_crear: ['compras', null], compra_agregar_insumo: ['compras', 'insumos'], compra_aprobar: ['compras', 'aprobar'], compra_anular: ['compras', 'anular'],
  recepcion_registrar_linea: ['recepciones', 'lineas'], recepcion_recibir: ['recepciones', 'recibir'], recepcion_cancelar: ['recepciones', 'cancelar'],
  inventario_inicial: ['lotes_insumos', null],
  ajuste_agregar_lote: ['ajustes', 'lotes'], ajuste_aprobar: ['ajustes', 'aprobar'], ajuste_anular: ['ajustes', 'anular'],
  produccion_crear: ['producciones', null], produccion_aprobar: ['producciones', 'aprobar'], produccion_anular: ['producciones', 'anular'],
  factura_crear: ['facturas', null], factura_agregar_producto: ['facturas', 'productos'], factura_descuento: ['facturas', 'descuento'], factura_enviar: ['facturas', 'enviar'],
  factura_aprobar: ['facturas', 'aprobar'], factura_anular: ['facturas', 'anular'],
  comanda_preparar: ['comandas', 'preparar'], comanda_entregar: ['comandas', 'entregar'], comanda_cancelar: ['comandas', 'cancelar'],
  reserva_crear: ['reservas', null], reserva_confirmar: ['reservas', 'confirmar'], reserva_cancelar: ['reservas', 'cancelar'],
  reserva_asistio: ['reservas', 'asistio'], reserva_no_asistio: ['reservas', 'no-asistio'],
  pago_generar_nomina: ['pagos', 'nomina'], pago_agregar_bonificacion: ['pagos', 'bonificaciones'], pago_agregar_descuento: ['pagos', 'descuentos'],
  pago_aprobar: ['pagos', 'aprobar'], pago_anular: ['pagos', 'anular'],
  asiento_agregar_linea: ['asientos', 'lineas'], asiento_aprobar: ['asientos', 'aprobar'], asiento_reabrir: ['asientos', 'reabrir'], asiento_anular: ['asientos', 'anular'],
  usuario_crear: ['usuarios', null], usuario_restablecer_clave: ['usuarios', 'restablecer-clave'],
  usuario_desbloquear: ['usuarios', 'desbloquear'], usuario_cerrar_sesiones: ['usuarios', 'cerrar-sesiones'],
};

/* ------------------------------ API PÚBLICA ------------------------------ */
DF.api = {
  modo: 'api',

  async login(usuario, clave) {
    try {
      const r = await pedir('POST', '/auth/login', { cuerpo: { usuario: String(usuario || '').trim().toLowerCase(), clave }, sinToken: true });
      DF.almacen.guardar('sessionStorage', CLAVE_SESION, { token: r.datos.token });
      perfilCache = { usuario: r.datos.usuario, permisos: r.datos.permisos };
      return { ok: true, token: r.datos.token, perfil: r.datos.usuario };
    } catch (e) {
      // Credenciales incorrectas o usuario bloqueado: es una respuesta, no una falla.
      if (e.pista === 'SESION' || e.pista === 'usuario' || e.pista === 'clave') {
        return { ok: false, mensaje: e.message, intentos_restantes: e.intentosRestantes };
      }
      throw e;
    }
  },

  /**
   * Registro desde la pantalla de ingreso: cuenta para un empleado activo
   * (identificado por su cédula). Devuelve { usuario, nombre, activada }.
   * Los errores de validación llegan en e.errores ({ campo: mensaje }).
   */
  async registrar({ cedula, usuario, clave }) {
    const r = await pedir('POST', '/auth/registro', {
      cuerpo: { cedula: String(cedula || '').trim(), usuario: String(usuario || '').trim().toLowerCase(), clave },
      sinToken: true,
    });
    return r.datos;
  },

  async logout() {
    try { if (token()) await pedir('POST', '/auth/logout'); } catch (e) { /* la sesión ya no era válida */ }
    perfilCache = null;
    DF.almacen.borrar('sessionStorage', CLAVE_SESION);
  },

  async sesion() {
    if (!token()) throw new DF.ErrorApi('Inicia sesión para continuar.', 'SESION');
    return (await cargarPerfil()).usuario;
  },

  /**
   * La API cierra la sesión tras unos minutos sin peticiones. Si el usuario
   * está trabajando (p. ej. llenando un formulario largo) pero no ha habido
   * peticiones en un rato, avisa a la API que sigue activo.
   */
  async mantenerSesion() {
    if (!token() || Date.now() - ultimaPeticion < 4 * 60 * 1000) return;
    await cargarPerfil();
  },

  async cambiarClave(actual, nueva) {
    try {
      const r = await pedir('POST', '/auth/cambiar-clave', { cuerpo: { clave_actual: actual, clave_nueva: nueva } });
      DF.almacen.guardar('sessionStorage', CLAVE_SESION, { token: r.datos.token }); // el anterior dejó de valer
      return { mensaje: 'Tu clave fue cambiada.' };
    } catch (e) {
      if (/clave actual/i.test(e.message)) e.pista = 'clave_actual';
      throw e;
    }
  },

  /** Tablas visibles y lo que el usuario puede hacer en cada una (según sus permisos). */
  async esquema() {
    if (!perfilCache) await cargarPerfil();
    const res = {};
    for (const [t, r] of Object.entries(ESQ)) {
      const ver = r.m === 'CATALOGOS' || tiene(r.m, r.v || 'VER');
      if (!ver) continue;
      res[t] = {
        ...r,
        puede_escribir: tiene(r.m, r.e),
        acciones: Object.entries(ACCIONES).filter(([, a]) => a.t === t && tiene(a.m, a.a)).map(([n]) => n),
      };
    }
    return res;
  },

  async listar(tabla, opciones) {
    const op = opciones || {};
    const consulta = {
      pagina: op.pagina || 1, limite: Math.min(op.limite || CONFIG.porPagina, 100), q: op.buscar ? String(op.buscar).trim().slice(0, 60) : null,
      desde: op.desde, hasta: op.hasta, etiquetas: 'true',
      orden: op.orden ? (op.dir === 'desc' ? '-' : '') + op.orden : null,
    };
    for (const [k, v] of Object.entries(op.filtros || {})) {
      if (v === null || v === undefined || v === '') continue;
      consulta[k] = Array.isArray(v) ? v.map(String) : String(v);
    }
    const r = await pedir('GET', ruta(tabla), { consulta });
    return { filas: r.datos, total: r.paginacion.total, pagina: r.paginacion.pagina, limite: r.paginacion.limite, etiquetas: r.etiquetas || {} };
  },

  async obtener(tabla, clave) {
    const r = await pedir('GET', caminoRegistro(tabla, clave), { consulta: { etiquetas: 'true' } });
    return { fila: r.datos, etiquetas: r.etiquetas || {} };
  },

  async opciones(tabla, buscarTexto, filtros, inactivos) {
    const consulta = { q: buscarTexto || null, inactivos: inactivos ? 'true' : null };
    for (const [k, v] of Object.entries(filtros || {})) if (v !== null && v !== undefined) consulta[k] = String(v);
    const r = await pedir('GET', `${ruta(tabla)}/opciones`, { consulta });
    return r.datos;
  },

  /** Crear (clave = null) o editar. Devuelve la clave primaria del registro. */
  async guardar(tabla, datos, clave) {
    const pk = ESQ[tabla].pk;
    if (clave) {
      const r = await pedir('PATCH', caminoRegistro(tabla, clave), { cuerpo: limpio(datos) });
      return Object.fromEntries(pk.map((c) => [c, r.datos[c]]));
    }
    const r = await pedir('POST', ruta(tabla), { cuerpo: limpio(datos) });
    // CRUD devuelve el registro; las tablas que se crean con su proceso devuelven { id }.
    return Object.fromEntries(pk.map((c, i) => [c, r.datos[c] ?? (i === 0 ? r.datos.id : null)]));
  },

  async eliminar(tabla, clave) {
    const r = await pedir('DELETE', caminoRegistro(tabla, clave));
    return r.datos ? 'inactivado' : 'eliminado';
  },

  async accion(nombre, parametros) {
    const destino = RUTAS_ACCION[nombre];
    if (!destino) throw new DF.ErrorApi('La acción solicitada no existe.', 'RECURSO');
    const [tabla, segmento] = destino;
    const pk = ESQ[tabla].pk[0];
    const cuerpo = limpio(parametros);
    let camino = ruta(tabla);
    if (segmento) {
      if (!cuerpo[pk]) throw new DF.ErrorApi('Falta el documento sobre el que se aplica la acción.', pk);
      camino += `/${encodeURIComponent(cuerpo[pk])}/${segmento}`;
      delete cuerpo[pk];
    }
    for (const [k, v] of Object.entries(cuerpo)) if (v === null) delete cuerpo[k];
    const r = await pedir('POST', camino, { cuerpo });
    const resultado = r.datos?.resultado;
    return {
      ok: !(nombre === 'asiento_aprobar' && resultado && !String(resultado).startsWith('APR')),
      mensaje: r.mensaje,
      id: r.datos?.id, // solo los procesos que crean un documento devuelven su código
    };
  },

  async tablero() {
    return (await pedir('GET', '/tablero')).datos;
  },
};

export default DF.api;
