/* =========================================================================
   RUTAS · Modificadores vendidos: /api/proxfacxmod
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/proxfacxmod.model');
const controlador = require('../controllers/proxfacxmod.controller');

const router = Router();
const ID = '/:id_factura/:pxf_linea/:id_modificador';
const ALLOW = 'GET';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Modificadores vendidos: no se crean directamente; se guardan al agregar un producto con sus modificadores en la factura.', ALLOW));
router.put(ID, mw.noPermitido('Modificadores vendidos: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Modificadores vendidos: no se modifican directamente.', ALLOW));
router.delete(ID, mw.noPermitido('Modificadores vendidos: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
