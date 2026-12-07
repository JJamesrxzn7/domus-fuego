/* =========================================================================
   RUTAS · Recepciones: /api/recepciones
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/recepciones.model');
const controlador = require('../controllers/recepciones.controller');

const router = Router();
const ID = '/:id_recibo';
const ALLOW = 'GET, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/lineas`, mw.permiso(modelo.modulo, 'RECIBIR'), mw.validarId(modelo), mw.validarAccion(modelo, 'registrarLinea'), controlador.accion('registrarLinea'));
router.post(`${ID}/recibir`, mw.permiso(modelo.modulo, 'RECIBIR'), mw.validarId(modelo), mw.validarAccion(modelo, 'recibir'), controlador.accion('recibir'));
router.post(`${ID}/cancelar`, mw.permiso(modelo.modulo, 'RECIBIR'), mw.validarId(modelo), mw.validarAccion(modelo, 'cancelar'), controlador.accion('cancelar'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Recepciones: no se crean directamente; se generan al aprobar la orden de compra.', ALLOW));
router.delete(ID, mw.noPermitido('Recepciones: no se eliminan para conservar el historial; usa POST /api/recepciones/:id_recibo/cancelar.', ALLOW));

module.exports = router;
