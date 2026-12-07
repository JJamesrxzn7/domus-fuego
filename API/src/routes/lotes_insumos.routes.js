/* =========================================================================
   RUTAS · Lotes: /api/lotes-insumos
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/lotes_insumos.model');
const controlador = require('../controllers/lotes_insumos.controller');

const router = Router();
const ID = '/:id_lote';
const ALLOW = 'GET, POST';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'AJUSTAR'), mw.validarAccion(modelo, 'inventarioInicial'), controlador.accion('inventarioInicial'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.put(ID, mw.noPermitido('Lotes: no se modifican directamente; usa sus procesos.', ALLOW));
router.patch(ID, mw.noPermitido('Lotes: no se modifican directamente; usa sus procesos.', ALLOW));
router.delete(ID, mw.noPermitido('Lotes: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
