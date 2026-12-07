/* =========================================================================
   RUTAS · Parámetros del sistema: /api/parametros
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/parametros.model');
const controlador = require('../controllers/parametros.controller');

const router = Router();
const ID = '/:par_clave';
const ALLOW = 'GET, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Parámetros del sistema: no se crean directamente; los parámetros vienen definidos por el sistema.', ALLOW));
router.delete(ID, mw.noPermitido('Parámetros del sistema: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
