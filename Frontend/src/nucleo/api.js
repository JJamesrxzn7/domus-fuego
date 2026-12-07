/* =========================================================================
   DOMUS FUEGO · Comunicación con la base de datos (Supabase / PostgREST)
   - Tiempo máximo de espera, detección de "sin conexión" y respuestas inválidas.
   - Los errores técnicos se traducen a mensajes claros para el cliente;
     el detalle técnico solo va a la consola del navegador.
   ========================================================================= */
import CONFIG from './config.js';

/** Error controlado: siempre trae un mensaje apto para mostrar al cliente. */
export class ErrorApi extends Error {
  /**
   * @param {'sin-conexion'|'tiempo'|'regla'|'datos'|'permiso'|'saturado'|'servidor'|'respuesta'} tipo
   * @param {string} mensaje  texto para el cliente
   * @param {boolean} reintentable  si tiene sentido volver a intentar
   */
  constructor(tipo, mensaje, reintentable) {
    super(mensaje);
    this.name = 'ErrorApi';
    this.tipo = tipo;
    this.reintentable = Boolean(reintentable);
  }
}

const MENSAJES = {
  'sin-conexion': 'Parece que no tienes conexión a internet. Revisa tu conexión e inténtalo de nuevo.',
  tiempo: 'El servidor está tardando demasiado en responder. Inténtalo de nuevo en unos segundos.',
  datos: 'Alguno de los datos no tiene el formato correcto. Revísalos e inténtalo de nuevo.',
  permiso: 'El sistema de reservas en línea no está disponible en este momento.',
  saturado: 'Estamos recibiendo muchas solicitudes. Espera un minuto e inténtalo de nuevo.',
  servidor: 'Nuestro sistema tiene un problema temporal. Inténtalo de nuevo en unos minutos.',
  respuesta: 'Recibimos una respuesta inesperada del servidor. Inténtalo de nuevo.',
};

/** Traduce la respuesta de error de PostgREST/PostgreSQL a un ErrorApi. */
function interpretarError(estado, cuerpo) {
  const codigo = cuerpo && typeof cuerpo.code === 'string' ? cuerpo.code : '';
  const mensaje = cuerpo && typeof cuerpo.message === 'string' ? cuerpo.message : '';

  // P0001 = reglas de negocio lanzadas por NUESTRAS funciones (mensajes redactados para el cliente).
  if (codigo === 'P0001' && mensaje && mensaje.length <= 200) return new ErrorApi('regla', mensaje, false);
  // 22xxx = datos con formato inválido (fecha, número, texto demasiado largo…). 23xxx = restricciones.
  if (/^2[23]/.test(codigo)) return new ErrorApi('datos', MENSAJES.datos, false);
  if (estado === 401 || estado === 403 || codigo === '42501' || codigo === 'PGRST301') return new ErrorApi('permiso', MENSAJES.permiso, false);
  if (estado === 404 || codigo === 'PGRST202') return new ErrorApi('permiso', MENSAJES.permiso, false);
  if (estado === 429) return new ErrorApi('saturado', MENSAJES.saturado, true);
  if (estado === 408 || estado === 504) return new ErrorApi('tiempo', MENSAJES.tiempo, true);
  return new ErrorApi('servidor', MENSAJES.servidor, true);
}

/** Llama una función pública de la base de datos. */
async function rpc(funcion, cuerpo, opciones) {
  const { supabaseUrl, supabaseClavePublica, tiempoMaximoRespuesta } = CONFIG;
  if (!supabaseUrl || !supabaseClavePublica) throw new ErrorApi('permiso', MENSAJES.permiso, false);
  if (navigator.onLine === false) throw new ErrorApi('sin-conexion', MENSAJES['sin-conexion'], true);

  const control = new AbortController();
  const externo = opciones && opciones.signal;
  if (externo) externo.addEventListener('abort', () => control.abort(), { once: true });
  let porTiempo = false;
  const temporizador = setTimeout(() => {
    porTiempo = true;
    control.abort();
  }, tiempoMaximoRespuesta);

  let respuesta;
  try {
    respuesta = await fetch(`${supabaseUrl.replace(/\/+$/, '')}/rest/v1/rpc/${funcion}`, {
      method: 'POST',
      headers: {
        apikey: supabaseClavePublica,
        Authorization: `Bearer ${supabaseClavePublica}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify(cuerpo || {}),
      signal: control.signal,
      cache: 'no-store',
    });
  } catch (e) {
    clearTimeout(temporizador);
    if (porTiempo) throw new ErrorApi('tiempo', MENSAJES.tiempo, true);
    if (externo && externo.aborted) throw e; // cancelado a propósito (p. ej. al salir de la página)
    console.error('[Domus Fuego] Error de red al llamar', funcion, e);
    throw new ErrorApi('sin-conexion', MENSAJES['sin-conexion'], true);
  }

  let datos = null;
  try {
    const texto = await respuesta.text();
    datos = texto ? JSON.parse(texto) : null;
  } catch (e) {
    clearTimeout(temporizador);
    if (porTiempo) throw new ErrorApi('tiempo', MENSAJES.tiempo, true);
    console.error('[Domus Fuego] Respuesta no es JSON en', funcion, respuesta.status, e);
    // Un error del servidor suele venir como página HTML (502, 503…): se informa según el estado.
    if (!respuesta.ok) throw interpretarError(respuesta.status, null);
    throw new ErrorApi('respuesta', MENSAJES.respuesta, true);
  }
  clearTimeout(temporizador);

  if (!respuesta.ok) {
    const error = interpretarError(respuesta.status, datos);
    if (error.tipo !== 'regla') console.error('[Domus Fuego] Error del servidor', funcion, respuesta.status, datos);
    throw error;
  }
  return datos;
}

/** Limpia la carta recibida: descarta lo que no tenga la forma esperada. */
export function sanearCarta(datos) {
  if (!Array.isArray(datos)) return null;
  const texto = (v, max) => (typeof v === 'string' && v.trim() ? v.trim().slice(0, max) : null);
  const carta = datos
    .map((c) => ({
      categoria: texto(c && c.categoria, 60),
      descripcion: texto(c && c.descripcion, 300),
      productos: (Array.isArray(c && c.productos) ? c.productos : [])
        .filter((p) => p && texto(p.nombre, 80) && Number.isFinite(Number(p.precio)) && Number(p.precio) >= 0)
        .map((p) => ({
          id_producto: texto(p.id_producto, 10) || texto(p.nombre, 80),
          nombre: texto(p.nombre, 80),
          detalle: texto(p.detalle, 300),
          porcion: texto(p.porcion, 40),
          precio: Number(p.precio),
          imagen_url: texto(p.imagen_url, 300),
          opciones: (Array.isArray(p.opciones) ? p.opciones : [])
            .filter((g) => g && texto(g.grupo, 60))
            .map((g) => ({
              grupo: texto(g.grupo, 60),
              minimo: Number(g.minimo) || 0,
              modificadores: (Array.isArray(g.modificadores) ? g.modificadores : [])
                .filter((m) => m && texto(m.nombre, 60))
                .map((m) => ({ nombre: texto(m.nombre, 60), precio_extra: Number(m.precio_extra) || 0 })),
            })),
        })),
    }))
    .filter((c) => c.categoria && c.productos.length);
  return carta.length ? carta : null;
}

export const api = {
  async obtenerCarta(signal) {
    const carta = sanearCarta(await rpc('fn_menu_publico', {}, { signal }));
    if (!carta) throw new ErrorApi('respuesta', MENSAJES.respuesta, true);
    return carta;
  },

  /** Devuelve el código de la reserva (p. ej. RES0000012). */
  async crearReserva(d) {
    const id = await rpc('sp_reserva_crear', {
      p_nombre_contacto: d.nombre,
      p_telefono: d.telefono,
      p_fecha: d.fecha,
      p_hora: d.hora,
      p_num_personas: d.personas,
      p_ocasion: d.ocasion,
      p_observaciones: d.nota,
    });
    const codigo = typeof id === 'string' ? id.trim() : '';
    if (!/^RES\d{7}$/.test(codigo)) {
      console.error('[Domus Fuego] Código de reserva inesperado:', id);
      throw new ErrorApi('respuesta', 'No pudimos confirmar si tu reserva se registró. Antes de intentarlo de nuevo, contáctanos para evitar una reserva duplicada.', false);
    }
    return codigo;
  },
};
