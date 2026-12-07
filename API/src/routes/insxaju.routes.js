/* =========================================================================
   RUTAS · Detalle de ajustes: /api/insxaju
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/insxaju.model');
const controlador = require('../controllers/insxaju.controller');

const router = Router();
const ID = '/:id_ajuste/:id_lote';
const ALLOW = 'GET, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Detalle de ajustes: no se crean directamente; usa POST /api/ajustes/:id_ajuste/lotes.', ALLOW));
router.put(ID, mw.noPermitido('Detalle de ajustes: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Detalle de ajustes: no se modifican directamente.', ALLOW));

module.exports = router;
