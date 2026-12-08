/* =========================================================================
   ESLABÓN 4 · VALIDACIÓN DE DATOS
   Revisa params, query y body ANTES de llegar al controlador, con las mismas
   reglas de la base (tipos, largos, obligatorios, CHECK, rangos).
   Si algo falla responde 400 con la lista de errores por campo y la cadena
   se detiene: el controlador y la base nunca reciben datos mal formados.
   Las reglas salen de cada modelo (models/<tabla>.model.js).
   ========================================================================= */
'use strict';

const ErrorApi = require('../utils/ErrorApi');

const RE_FECHA = /^\d{4}-\d{2}-\d{2}$/;
const RE_HORA = /^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/;
const RE_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const RE_CONTROL = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;
const RESERVADOS_CONSULTA = new Set(['pagina', 'page', 'limite', 'limit', 'q', 'desde', 'hasta', 'orden', 'etiquetas', 'inactivos']);

function fechaValida(texto) {
  if (!RE_FECHA.test(texto)) return false;
  const d = new Date(`${texto}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === texto;
}

/**
 * Valida un valor contra la especificación de su columna o parámetro.
 * Devuelve [valorNormalizado, mensajeDeError|null].
 */
function revisarValor(valor, spec) {
  if (valor === null || valor === undefined || valor === '') {
    return spec.requerido ? [null, 'Es obligatorio.'] : [null, null];
  }
  let v = valor;
  switch (spec.tipo) {
    case 'char': case 'varchar': case 'texto': {
      if (typeof v === 'number') v = String(v);
      if (typeof v !== 'string') return [v, 'Debe ser texto.'];
      v = v.trim();
      if (!v.length) return spec.requerido ? [null, 'Es obligatorio.'] : [null, null];
      if (spec.largo && v.length > spec.largo) return [v, `Máximo ${spec.largo} caracteres (enviaste ${v.length}).`];
      if (RE_CONTROL.test(v)) return [v, 'Tiene caracteres no permitidos.'];
      if (spec.patron && !new RegExp(spec.patron).test(v)) return [v, spec.mensajePatron || 'El formato no es válido.'];
      break;
    }
    case 'uuid':
      if (typeof v !== 'string' || !RE_UUID.test(v)) return [v, 'Debe ser un UUID.'];
      break;
    case 'entero': case 'entero_corto': {
      const n = typeof v === 'string' && /^-?\d+$/.test(v.trim()) ? Number(v) : v;
      if (!Number.isInteger(n)) return [v, 'Debe ser un número entero.'];
      const limite = spec.tipo === 'entero_corto' ? 32_767 : 2_147_483_647;
      if (Math.abs(n) > limite) return [v, 'El número es demasiado grande.'];
      v = n;
      break;
    }
    case 'decimal': {
      const texto = typeof v === 'number' ? String(v) : typeof v === 'string' ? v.trim() : '';
      if (!/^-?\d+(\.\d+)?$/.test(texto) || !Number.isFinite(Number(texto))) return [v, 'Debe ser un número (usa punto para decimales).'];
      const [entera, dec = ''] = texto.replace('-', '').split('.');
      if (spec.escala !== undefined && dec.length > spec.escala) return [v, `Máximo ${spec.escala} decimales.`];
      if (spec.precision && entera.replace(/^0+/, '').length > spec.precision - (spec.escala || 0)) return [v, 'El número es demasiado grande.'];
      v = Number(texto);
      break;
    }
    case 'bool':
      if (v === 'true' || v === 'false') v = v === 'true';
      if (typeof v !== 'boolean') return [v, 'Debe ser verdadero o falso (true/false).'];
      break;
    case 'fecha':
      if (typeof v !== 'string' || !fechaValida(v.slice(0, 10))) return [v, 'Fecha no válida (formato AAAA-MM-DD).'];
      v = v.slice(0, 10);
      break;
    case 'hora':
      if (typeof v !== 'string' || !RE_HORA.test(v)) return [v, 'Hora no válida (formato HH:MM).'];
      break;
    case 'fechahora':
      if (typeof v !== 'string' || Number.isNaN(Date.parse(v))) return [v, 'Fecha y hora no válidas (formato ISO 8601).'];
      break;
    case 'lista': {
      if (!Array.isArray(v)) return [v, 'Debe ser una lista.'];
      if (spec.minimo && v.length < spec.minimo) return [v, spec.mensajeMinimo || `Elige al menos ${spec.minimo}.`];
      if (v.length > (spec.maximo || 50)) return [v, 'La lista es demasiado larga.'];
      const malos = v.filter((x) => typeof x !== 'string' || !x.trim() || x.length > (spec.largoElemento || 10));
      if (malos.length) return [v, 'La lista tiene códigos no válidos.'];
      v = v.map((x) => x.trim());
      break;
    }
    case 'json':
      break;
    default:
      return [v, 'Tipo no soportado.'];
  }
  if (spec.valores && !spec.valores.includes(v)) return [v, `Valor no permitido. Opciones: ${spec.valores.join(', ')}.`];
  if (typeof v === 'number') {
    if (spec.min !== undefined && v < spec.min) return [v, `Debe ser mayor o igual a ${spec.min}.`];
    if (spec.minExclusivo !== undefined && v <= spec.minExclusivo) return [v, `Debe ser mayor a ${spec.minExclusivo}.`];
    if (spec.max !== undefined && v > spec.max) return [v, `Debe ser menor o igual a ${spec.max}.`];
    if (spec.maxExclusivo !== undefined && v >= spec.maxExclusivo) return [v, `Debe ser menor a ${spec.maxExclusivo}.`];
    if (spec.distintoDe !== undefined && v === spec.distintoDe) return [v, `No puede ser ${spec.distintoDe}.`];
  }
  return [v, null];
}

function errorValidacion(errores) {
  return ErrorApi.solicitud('Revisa los datos enviados.', { codigo: 'VALIDACION', errores, campo: errores[0]?.campo });
}

function esObjetoPlano(x) {
  return x !== null && typeof x === 'object' && !Array.isArray(x);
}

/** Valida la clave primaria de la URL (/:id o /:id1/:id2 en claves compuestas). */
function validarId(modelo) {
  return function revisarId(req, res, next) {
    const errores = [];
    for (const col of modelo.pk) {
      const spec = { ...modelo.columnas[col], requerido: true, valores: undefined };
      const [v, error] = revisarValor(req.params[col], spec);
      if (error) errores.push({ campo: col, mensaje: error });
      else req.params[col] = v;
    }
    return errores.length ? next(errorValidacion(errores)) : next();
  };
}

/**
 * Valida el cuerpo para crear (POST), reemplazar (PUT) o actualizar (PATCH).
 * @param {'crear'|'reemplazar'|'parcial'} modo
 */
function validarCuerpo(modelo, modo) {
  const creando = modo === 'crear';
  const editables = new Set(modelo.editables({ creando }));
  return function revisarCuerpo(req, res, next) {
    if (!esObjetoPlano(req.body)) return next(ErrorApi.solicitud('El cuerpo debe ser un objeto JSON.', { codigo: 'VALIDACION' }));
    const cuerpo = {};
    const errores = [];

    for (const [col, valor] of Object.entries(req.body)) {
      if (!modelo.columnas[col] || modelo.ocultas.has(col)) {
        if (col === 'clave' && req.permiteClave) continue; // la procesa el middleware hash
        errores.push({ campo: col, mensaje: 'Campo desconocido.' });
      } else if (editables.has(col)) {
        cuerpo[col] = valor;
      }
      // Los campos calculados, de auditoría o la clave primaria se ignoran.
    }

    for (const col of editables) {
      const spec = modelo.columnas[col];
      const presente = Object.hasOwn(cuerpo, col);
      if (!presente) {
        if (modo === 'parcial') continue;
        if (modo === 'crear' && (spec.defecto || !spec.requerido)) continue;
        if (modo === 'reemplazar' && !spec.requerido) { cuerpo[col] = null; continue; }
      }
      const [v, error] = revisarValor(cuerpo[col], spec);
      if (error) errores.push({ campo: col, mensaje: error });
      else cuerpo[col] = v;
    }

    if (!errores.length) {
      for (const regla of modelo.reglasTabla) {
        const mensaje = regla(cuerpo, modo);
        if (mensaje) errores.push(mensaje);
      }
    }
    if (errores.length) return next(errorValidacion(errores));
    if (modo === 'parcial' && !Object.keys(cuerpo).length && !req.body.clave) {
      return next(ErrorApi.solicitud('Envía al menos un campo para modificar.', { codigo: 'VALIDACION' }));
    }
    if (req.body.clave !== undefined) cuerpo.clave = req.body.clave;
    req.body = cuerpo;
    return next();
  };
}

/** Valida los parámetros de un proceso (aprobar, agregar producto…). */
function validarAccion(modelo, nombre) {
  const parametros = modelo.acciones[nombre].parametros || {};
  const parametrosUrl = modelo.acciones[nombre].parametrosUrl || {};
  return function revisarAccion(req, res, next) {
    const cuerpo = req.body === undefined ? {} : req.body;
    if (!esObjetoPlano(cuerpo)) return next(ErrorApi.solicitud('El cuerpo debe ser un objeto JSON.', { codigo: 'VALIDACION' }));
    const salida = {};
    const errores = [];
    // Segmentos extra de la URL (ej. /facturas/:id_factura/productos/:pxf_linea).
    for (const [col, spec] of Object.entries(parametrosUrl)) {
      const [v, error] = revisarValor(req.params[col], spec);
      if (error) errores.push({ campo: col, mensaje: error });
      else req.params[col] = v;
    }
    for (const col of Object.keys(cuerpo)) {
      if (!parametros[col]) errores.push({ campo: col, mensaje: 'Parámetro desconocido para esta acción.' });
    }
    for (const [col, spec] of Object.entries(parametros)) {
      const [v, error] = revisarValor(cuerpo[col], spec);
      if (error) errores.push({ campo: col, mensaje: error });
      else salida[col] = v ?? spec.porDefecto ?? null;
    }
    if (errores.length) return next(errorValidacion(errores));
    req.body = salida;
    return next();
  };
}

/** Valida los filtros del listado: ?q=, ?desde=, ?hasta=, ?orden=, ?<columna>=valor[,valor]. */
function validarConsulta(modelo) {
  const visibles = new Set(modelo.visibles);
  return function revisarConsulta(req, res, next) {
    const errores = [];
    const consulta = { filtros: {} };
    for (const [clave, crudo] of Object.entries(req.query)) {
      if (Array.isArray(crudo) || typeof crudo !== 'string') {
        errores.push({ campo: clave, mensaje: 'Envía el parámetro una sola vez.' });
        continue;
      }
      if (RESERVADOS_CONSULTA.has(clave)) continue;
      if (modelo.filtrosEspeciales[clave]) {
        if (crudo === 'true') (consulta.especiales = consulta.especiales || []).push(clave);
        else if (crudo !== 'false' && crudo !== '') errores.push({ campo: clave, mensaje: 'Usa true o false.' });
        continue;
      }
      if (!visibles.has(clave)) { errores.push({ campo: clave, mensaje: 'No se puede filtrar por este campo.' }); continue; }
      const spec = { ...modelo.columnas[clave], requerido: true };
      const valores = crudo.split(',').slice(0, 20);
      const limpios = [];
      for (const x of valores) {
        const [v, error] = revisarValor(x, spec);
        if (error) errores.push({ campo: clave, mensaje: error });
        else limpios.push(v);
      }
      consulta.filtros[clave] = limpios.length === 1 ? limpios[0] : limpios;
    }

    const { q, desde, hasta, orden } = req.query;
    if (typeof q === 'string' && q.trim()) {
      if (q.length > 60) errores.push({ campo: 'q', mensaje: 'La búsqueda admite hasta 60 caracteres.' });
      else consulta.q = q.trim();
    }
    for (const [campo, valor] of [['desde', desde], ['hasta', hasta]]) {
      if (valor === undefined) continue;
      if (!modelo.columnaFecha) errores.push({ campo, mensaje: 'Esta tabla no se filtra por fecha.' });
      else if (!fechaValida(String(valor))) errores.push({ campo, mensaje: 'Fecha no válida (formato AAAA-MM-DD).' });
      else consulta[campo] = valor;
    }
    if (consulta.desde && consulta.hasta && consulta.desde > consulta.hasta) {
      errores.push({ campo: 'hasta', mensaje: '"hasta" no puede ser anterior a "desde".' });
    }
    if (typeof orden === 'string' && orden) {
      consulta.orden = [];
      for (const parte of orden.split(',').slice(0, 3)) {
        const desc = parte.startsWith('-');
        const col = desc ? parte.slice(1) : parte;
        if (!visibles.has(col)) errores.push({ campo: 'orden', mensaje: `No se puede ordenar por "${col}".` });
        else consulta.orden.push([col, desc ? 'desc' : 'asc']);
      }
    }
    if (errores.length) return next(errorValidacion(errores));
    req.consulta = consulta;
    return next();
  };
}

/** Esquema simple para cuerpos fijos (login, cambio de clave). */
function validarEsquema(esquema) {
  return function revisarEsquema(req, res, next) {
    const cuerpo = esObjetoPlano(req.body) ? req.body : {};
    const salida = {};
    const errores = [];
    for (const [campo, spec] of Object.entries(esquema)) {
      const valor = cuerpo[campo];
      // Las claves no se recortan: un espacio al inicio o al final es parte de la clave.
      if (spec.tipo === 'clave') {
        if (typeof valor !== 'string' || !valor.length) errores.push({ campo, mensaje: 'Es obligatorio.' });
        else if (valor.length > 72) errores.push({ campo, mensaje: 'Máximo 72 caracteres.' });
        else salida[campo] = valor;
        continue;
      }
      const [v, error] = revisarValor(valor, spec);
      if (error) errores.push({ campo, mensaje: error });
      else salida[campo] = v;
    }
    if (errores.length) return next(errorValidacion(errores));
    req.body = salida;
    return next();
  };
}

module.exports = { validarId, validarCuerpo, validarAccion, validarConsulta, validarEsquema, revisarValor };
