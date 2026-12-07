/* =========================================================================
   RUTAS · Nómina por empleado: /api/pagxemp
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/pagxemp.model');
const controlador = require('../controllers/pagxemp.controller');

const router = Router();
const ID = '/:id_pago/:id_empleado';
const ALLOW = 'GET';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Nómina por empleado: no se crean directamente; usa POST /api/pagos/:id_pago/nomina.', ALLOW));
router.put(ID, mw.noPermitido('Nómina por empleado: no se modifican directamente.', ALLOW));
router.patch(ID, mw.noPermitido('Nómina por empleado: no se modifican directamente.', ALLOW));
router.delete(ID, mw.noPermitido('Nómina por empleado: no se eliminan para conservar el historial.', ALLOW));

module.exports = router;
