/* Rutas de sesión: /api/auth/... */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const controlador = require('../controllers/auth.controller');

const router = Router();

router.post('/login',
  mw.limiteLogin,
  mw.validarEsquema({ usuario: { tipo: 'varchar', largo: 30, requerido: true }, clave: { tipo: 'clave' } }),
  controlador.login);

// Registro público (sin token): misma limitación de intentos por IP que el login.
router.post('/registro',
  mw.limiteLogin,
  mw.validarEsquema({
    cedula: { tipo: 'varchar', largo: 20, requerido: true },
    usuario: { tipo: 'varchar', largo: 50, requerido: true },
    clave: { tipo: 'clave' },
  }),
  controlador.registro);

router.post('/logout', mw.auth({ permitirCambioPendiente: true }), controlador.logout);

router.get('/perfil', mw.auth({ permitirCambioPendiente: true }), controlador.perfil);

router.post('/cambiar-clave',
  mw.auth({ permitirCambioPendiente: true }),
  mw.validarEsquema({ clave_actual: { tipo: 'clave' }, clave_nueva: { tipo: 'clave' } }),
  controlador.cambiarClave);

module.exports = router;
