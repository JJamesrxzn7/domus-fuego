/* =========================================================================
   RUTAS · Roles de pago: /api/pagos
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/pagos.model');
const controlador = require('../controllers/pagos.controller');

const router = Router();
const ID = '/:id_pago';
const ALLOW = 'GET, POST, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarAccion(modelo, 'registrar'), controlador.accion('registrar'));
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/nomina`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'generarNomina'), controlador.accion('generarNomina'));
router.post(`${ID}/bonificaciones`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'agregarBonificacion'), controlador.accion('agregarBonificacion'));
router.post(`${ID}/descuentos`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'agregarDescuento'), controlador.accion('agregarDescuento'));
router.post(`${ID}/aprobar`, mw.permiso(modelo.modulo, 'APROBAR_ROL'), mw.validarId(modelo), mw.validarAccion(modelo, 'aprobar'), controlador.accion('aprobar'));
router.post(`${ID}/anular`, mw.permiso(modelo.modulo, 'APROBAR_ROL'), mw.validarId(modelo), mw.validarAccion(modelo, 'anular'), controlador.accion('anular'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.delete(ID, mw.noPermitido('Roles de pago: no se eliminan para conservar el historial; usa POST /api/pagos/:id_pago/anular.', ALLOW));

module.exports = router;
