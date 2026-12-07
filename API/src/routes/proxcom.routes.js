/* =========================================================================
   RUTAS · Detalle de comandas: /api/proxcom
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/proxcom.model');
const controlador = require('../controllers/proxcom.controller');

const router = Router();
const ID = '/:id_comanda/:pxf_linea';
const ALLOW = 'GET';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Detalle de comandas: no se crean directamente; se generan con POST /api/facturas/:id_factura/enviar.', ALLOW));
router.put(ID, mw.noPermitido('Detalle de comandas: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Detalle de comandas: no se modifican directamente.', ALLOW));
router.delete(ID, mw.noPermitido('Detalle de comandas: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
