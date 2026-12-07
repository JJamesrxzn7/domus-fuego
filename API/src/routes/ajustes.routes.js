/* =========================================================================
   RUTAS · Ajustes de inventario: /api/ajustes
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/ajustes.model');
const controlador = require('../controllers/ajustes.controller');

const router = Router();
const ID = '/:id_ajuste';
const ALLOW = 'GET, POST, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'AJUSTAR'), mw.validarAccion(modelo, 'registrar'), controlador.accion('registrar'));
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/lotes`, mw.permiso(modelo.modulo, 'AJUSTAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'agregarLote'), controlador.accion('agregarLote'));
router.post(`${ID}/aprobar`, mw.permiso(modelo.modulo, 'APROBAR_AJUSTE'), mw.validarId(modelo), mw.validarAccion(modelo, 'aprobar'), controlador.accion('aprobar'));
router.post(`${ID}/anular`, mw.permiso(modelo.modulo, 'APROBAR_AJUSTE'), mw.validarId(modelo), mw.validarAccion(modelo, 'anular'), controlador.accion('anular'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.delete(ID, mw.noPermitido('Ajustes de inventario: no se eliminan para conservar el historial; usa POST /api/ajustes/:id_ajuste/anular.', ALLOW));

module.exports = router;
