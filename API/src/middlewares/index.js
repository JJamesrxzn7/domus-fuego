/* =========================================================================
   CADENA DE RESPONSABILIDAD (Chain of Responsibility)
   -------------------------------------------------------------------------
   Cada middleware es un ESLABÓN: recibe la petición, hace UNA tarea y
   decide si la pasa al siguiente (`next()`) o corta la cadena
   (`next(error)`), en cuyo caso salta directo al manejador de errores.

   Orden en que pasa una petición (ver app.js y routes/):
     0. seguridad   HTTPS obligatorio + cabeceras (helmet)
     1. cors        ¿el origen está autorizado?
     2. logs        registra método, ruta, fecha, código y tiempo
        json        convierte el cuerpo a objeto (máx. 100 KB)
     3. auth        ¿token válido y cuenta activa?        → 401
        permiso     ¿su rol tiene el permiso?             → 403
     4. validacion  ¿params, query y body correctos?      → 400
     5. paginacion  pagina/limite (máximo 100) en los GET de listas
     6. hash        claves → bcrypt (solo rutas que lo necesitan)
        controlador → repositorio → ORM / procedimientos
     7. errores     último eslabón: todo error termina en JSON controlado
   ========================================================================= */
'use strict';

const cors = require('./cors');
const seguridad = require('./seguridad');
const logs = require('./logs');
const { auth, permiso } = require('./auth');
const validacion = require('./validacion');
const paginacion = require('./paginacion');
const hash = require('./hash');
const limiteLogin = require('./limiteLogin');
const errores = require('./errores');
const ErrorApi = require('../utils/ErrorApi');

/** Responde 405 cuando una tabla no admite un método (ej. borrar facturas). */
function noPermitido(mensaje, permitidos) {
  return function metodoNoPermitido(req, res, next) {
    const err = ErrorApi.noPermitido(mensaje);
    err.permitidos = permitidos;
    next(err);
  };
}

module.exports = {
  cors,
  ...seguridad,
  logs,
  auth,
  permiso,
  ...validacion,
  paginacion,
  ...hash,
  limiteLogin,
  noPermitido,
  ...errores,
};
