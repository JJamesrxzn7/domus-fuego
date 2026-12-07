/* =========================================================================
   RUTAS · Auditoría: /api/log-auditoria
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/log_auditoria.model');
const controlador = require('../controllers/log_auditoria.controller');

const router = Router();
const ID = '/:id_log';
const ALLOW = 'GET';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Auditoría: no se crean directamente; la bitácora la escribe la base de datos.', ALLOW));
router.put(ID, mw.noPermitido('Auditoría: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Auditoría: no se modifican directamente.', ALLOW));
router.delete(ID, mw.noPermitido('Auditoría: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
