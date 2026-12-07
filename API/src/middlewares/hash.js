/* =========================================================================
   ESLABÓN 6 · HASH DE CAMPOS SENSIBLES
   Si una petición trae una clave en texto plano (campo "clave"), este
   eslabón:
     1. verifica que sea fuerte,
     2. la convierte en hash bcrypt (costo 10, mismo formato que usa
        pgcrypto en la base, así sp_login la reconoce),
     3. la quita del cuerpo: la clave en claro nunca llega al repositorio,
        a los logs ni a la base.
   El hash queda en req.camposProtegidos para que el repositorio lo guarde.
   ========================================================================= */
'use strict';

const bcrypt = require('bcryptjs');
const ErrorApi = require('../utils/ErrorApi');

const COSTO = 10;

/** Reglas de clave (las mismas que pide el ERP). Devuelve el error o null. */
function problemaClave(clave) {
  if (typeof clave !== 'string') return 'La clave es obligatoria.';
  if (clave.length < 8) return 'La clave debe tener al menos 8 caracteres.';
  if (clave.length > 72) return 'La clave admite hasta 72 caracteres.';
  if (!/[a-z]/.test(clave) || !/[A-Z]/.test(clave) || !/\d/.test(clave)) {
    return 'La clave debe combinar mayúsculas, minúsculas y números.';
  }
  return null;
}

/** Utilidad: hash bcrypt compatible con crypt() de pgcrypto ($2a$). */
async function hashear(clave) {
  const hash = await bcrypt.hash(clave, COSTO);
  return hash.replace(/^\$2b\$/, '$2a$'); // mismo algoritmo; pgcrypto reconoce el prefijo $2a$
}

/** Marca la ruta para que la validación acepte el campo "clave". */
function permitirClave(req, res, next) {
  req.permiteClave = true;
  next();
}

/** Middleware para cuentas de usuario (PATCH/PUT /api/usuarios/:id). */
async function hashClaveUsuario(req, res, next) {
  if (req.body.clave === undefined) return next();
  const problema = problemaClave(req.body.clave);
  if (problema) return next(ErrorApi.solicitud(problema, { codigo: 'VALIDACION', campo: 'clave', errores: [{ campo: 'clave', mensaje: problema }] }));
  req.camposProtegidos = {
    usr_passwordhash: await hashear(req.body.clave),
    usr_requierecambioclave: true,   // la persona deberá cambiarla al ingresar
    usr_fechacambioclave: new Date(), // invalida los tokens emitidos antes
    usr_intentosfallidos: 0,
  };
  delete req.body.clave;
  return next();
}

module.exports = { hashClaveUsuario, permitirClave, hashear, problemaClave };
