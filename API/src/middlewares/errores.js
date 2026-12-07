/* =========================================================================
   ESLABÓN 7 (ÚLTIMO) · GESTIÓN DE ERRORES
   Cualquier eslabón anterior que falle llama a next(error) (o lanza una
   excepción en una función async: Express 5 la captura sola). Aquí llega
   todo y se responde SIEMPRE con JSON y el código correcto:
     - ErrorApi (validación, permisos, 404…)       → su propio código
     - Errores del ORM Prisma (P2002, P2025…)      → 404 / 409 / 400
     - Errores de PostgreSQL (RAISE de los sp_*,
       CHECK, llaves foráneas, únicos)             → 400 / 409
     - Cualquier otro                              → 500 sin detalles internos
   ========================================================================= */
'use strict';

const config = require('../config');
const ErrorApi = require('../utils/ErrorApi');

/** Busca el código y mensaje original de PostgreSQL dentro del error del ORM. */
function errorPostgres(err) {
  // El código original de PostgreSQL va en meta.driverAdapterError.cause.originalCode.
  // Los códigos propios de Prisma (P1000–P6999) no son de PostgreSQL y se ignoran.
  const candidatos = [err.meta?.driverAdapterError?.cause, err.meta?.driverAdapterError, err.cause, err.meta, err];
  const esDePrisma = (c) => /^P[1-9]\d{3}$/.test(c);
  for (const c of candidatos) {
    if (!c) continue;
    const propio = typeof c.code === 'string' && /^[0-9A-Z]{5}$/.test(c.code) && !esDePrisma(c.code) ? c.code : null;
    const codigo = (c.originalCode && c.originalCode !== 'N/A' ? c.originalCode : null) || propio;
    if (codigo) {
      return {
        codigo,
        mensaje: c.originalMessage || c.message || '',
        restriccion: c.constraint?.index || c.constraint || c.constraint_name || null,
        columna: c.column || c.constraint?.fields?.[0] || null,
        pista: c.hint || null,
      };
    }
  }
  // Prisma a veces solo deja el código en el texto del mensaje.
  const m = /Code: `([0-9A-Z]{5})`\. Message: `([\s\S]*?)`/.exec(err.message || '');
  return m ? { codigo: m[1], mensaje: m[2] } : null;
}

function limpiarMensaje(texto) {
  return String(texto || '').replace(/^ERROR:\s*/, '').split('\nCONTEXT')[0].trim();
}

/** Traduce cualquier error a { estado, cuerpo }. */
function traducir(err) {
  if (err instanceof ErrorApi) {
    return { estado: err.estado, error: { codigo: err.codigo || codigoPorEstado(err.estado), mensaje: err.message, campo: err.campo, errores: err.errores } };
  }
  // JSON mal formado o demasiado grande (body-parser de Express).
  if (err.type === 'entity.parse.failed') return { estado: 400, error: { codigo: 'JSON', mensaje: 'El cuerpo no es un JSON válido.' } };
  if (err.type === 'entity.too.large') return { estado: 413, error: { codigo: 'TAMANO', mensaje: 'El cuerpo de la petición es demasiado grande (máximo 100 KB).' } };

  // Errores conocidos del ORM.
  if (err.code === 'P2025') return { estado: 404, error: { codigo: 'NO_ENCONTRADO', mensaje: 'El registro no existe.' } };
  if (err.code === 'P2002') {
    const campos = [].concat(err.meta?.target || err.meta?.driverAdapterError?.cause?.constraint?.fields || []);
    return { estado: 409, error: { codigo: 'DUPLICADO', mensaje: `Ya existe un registro con ese valor${campos.length ? ` (${campos.join(', ')})` : ''}.`, campo: campos[0] || null } };
  }
  if (err.code === 'P2003') return { estado: 409, error: { codigo: 'REFERENCIA', mensaje: 'El dato hace referencia a un registro que no existe, o el registro está en uso por otros datos.' } };
  if (err.code === 'P2000') return { estado: 400, error: { codigo: 'VALIDACION', mensaje: 'Un valor es más largo de lo permitido.', campo: err.meta?.column_name || null } };

  const pg = errorPostgres(err);
  if (pg) {
    const mensaje = limpiarMensaje(pg.mensaje);
    switch (pg.codigo) {
      case 'P0001': // RAISE EXCEPTION de un procedimiento: es un mensaje de negocio para la persona
        return { estado: 400, error: { codigo: 'REGLA_NEGOCIO', mensaje, campo: pg.pista && /^[a-z_]+$/.test(pg.pista) ? pg.pista : null } };
      case '23505': return { estado: 409, error: { codigo: 'DUPLICADO', mensaje: 'Ya existe un registro con ese valor.', campo: pg.columna } };
      case '23503': return { estado: 409, error: { codigo: 'REFERENCIA', mensaje: 'El dato hace referencia a un registro que no existe, o el registro está en uso por otros datos.' } };
      case '23514': return { estado: 400, error: { codigo: 'VALIDACION', mensaje: `El valor no cumple una regla de la base${pg.restriccion ? ` (${pg.restriccion})` : ''}.` } };
      case '23502': return { estado: 400, error: { codigo: 'VALIDACION', mensaje: 'Falta un dato obligatorio.', campo: pg.columna } };
      case '22001': return { estado: 400, error: { codigo: 'VALIDACION', mensaje: 'Un valor es más largo de lo permitido.' } };
      case '22P02': case '22007': case '22008': case '22003':
        return { estado: 400, error: { codigo: 'VALIDACION', mensaje: 'Un valor no tiene el formato correcto.' } };
      case '40001': case '40P01': return { estado: 409, error: { codigo: 'CONCURRENCIA', mensaje: 'Otra operación modificó los mismos datos. Intenta de nuevo.' } };
      default: break;
    }
  }
  return null;
}

function codigoPorEstado(estado) {
  return { 400: 'VALIDACION', 401: 'SESION', 403: 'PERMISO', 404: 'NO_ENCONTRADO', 405: 'METODO', 409: 'CONFLICTO', 429: 'LIMITE' }[estado] || 'ERROR';
}

/** 404 para rutas que no existen (va antes del manejador final). */
function rutaNoEncontrada(req, res, next) {
  next(ErrorApi.noEncontrado(`La ruta ${req.method} ${req.originalUrl.split('?')[0]} no existe. Consulta GET /api para ver los recursos.`));
}

// eslint-disable-next-line no-unused-vars
function manejadorErrores(err, req, res, next) {
  const traducido = traducir(err);
  if (!traducido) {
    console.error(`[${new Date().toISOString()}] ERROR 500 · ${req.method} ${req.originalUrl} · ${req.id}\n`, err);
    return res.status(500).json({
      ok: false,
      error: {
        codigo: 'INTERNO',
        mensaje: 'Ocurrió un error inesperado en el servidor. Intenta de nuevo; si persiste, reporta el código.',
        referencia: req.id,
        ...(config.produccion ? {} : { detalle: String(err.message || err).slice(0, 500) }),
      },
    });
  }
  const { estado, error } = traducido;
  if (estado === 405) res.set('Allow', err.permitidos || 'GET');
  // Sin campos vacíos en la respuesta.
  for (const k of Object.keys(error)) if (error[k] === null || error[k] === undefined) delete error[k];
  return res.status(estado).json({ ok: false, error });
}

module.exports = { rutaNoEncontrada, manejadorErrores, traducir };
