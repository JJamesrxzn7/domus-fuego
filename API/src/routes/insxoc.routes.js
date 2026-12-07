/* =========================================================================
   RUTAS · Detalle de compras: /api/insxoc
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/insxoc.model');
const controlador = require('../controllers/insxoc.controller');

const router = Router();
const ID = '/:id_compra/:id_insumo';
const ALLOW = 'GET, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Detalle de compras: no se crean directamente; usa POST /api/compras/:id_compra/insumos.', ALLOW));
router.put(ID, mw.noPermitido('Detalle de compras: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Detalle de compras: no se modifican directamente.', ALLOW));

module.exports = router;
