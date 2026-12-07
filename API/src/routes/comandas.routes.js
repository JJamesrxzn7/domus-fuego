/* =========================================================================
   RUTAS · Comandas: /api/comandas
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/comandas.model');
const controlador = require('../controllers/comandas.controller');

const router = Router();
const ID = '/:id_comanda';
const ALLOW = 'GET';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/preparar`, mw.permiso(modelo.modulo, 'DESPACHAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'preparar'), controlador.accion('preparar'));
router.post(`${ID}/entregar`, mw.permiso(modelo.modulo, 'DESPACHAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'entregar'), controlador.accion('entregar'));
router.post(`${ID}/cancelar`, mw.permiso(modelo.modulo, 'DESPACHAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'cancelar'), controlador.accion('cancelar'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.post('/', mw.noPermitido('Comandas: no se crean directamente; se generan con POST /api/facturas/:id_factura/enviar.', ALLOW));
router.put(ID, mw.noPermitido('Comandas: no se modifican directamente; usa sus procesos.', ALLOW));
router.patch(ID, mw.noPermitido('Comandas: no se modifican directamente; usa sus procesos.', ALLOW));
router.delete(ID, mw.noPermitido('Comandas: no se eliminan para conservar el historial; usa POST /api/comandas/:id_comanda/cancelar.', ALLOW));

module.exports = router;
