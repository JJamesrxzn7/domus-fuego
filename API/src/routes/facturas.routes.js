/* =========================================================================
   RUTAS · Facturas: /api/facturas
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/facturas.model');
const controlador = require('../controllers/facturas.controller');

const router = Router();
const ID = '/:id_factura';
const ALLOW = 'GET, POST, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'FACTURAR'), mw.validarAccion(modelo, 'registrar'), controlador.accion('registrar'));
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/productos`, mw.permiso(modelo.modulo, 'FACTURAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'agregarProducto'), controlador.accion('agregarProducto'));
router.delete(`${ID}/productos/:pxf_linea`, mw.permiso(modelo.modulo, 'FACTURAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'quitarProducto'), controlador.accion('quitarProducto'));
router.post(`${ID}/descuento`, mw.permiso(modelo.modulo, 'FACTURAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'descuento'), controlador.accion('descuento'));
router.post(`${ID}/enviar`, mw.permiso(modelo.modulo, 'FACTURAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'enviar'), controlador.accion('enviar'));
router.post(`${ID}/aprobar`, mw.permiso(modelo.modulo, 'APROBAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'aprobar'), controlador.accion('aprobar'));
router.post(`${ID}/anular`, mw.permiso(modelo.modulo, 'ANULAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'anular'), controlador.accion('anular'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.delete(ID, mw.noPermitido('Facturas: no se eliminan para conservar el historial; usa POST /api/facturas/:id_factura/anular.', ALLOW));

module.exports = router;
