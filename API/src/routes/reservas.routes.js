/* =========================================================================
   RUTAS · Reservas: /api/reservas
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/reservas.model');
const controlador = require('../controllers/reservas.controller');

const router = Router();
const ID = '/:id_reserva';
const ALLOW = 'GET, POST, PUT, PATCH';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarAccion(modelo, 'registrar'), controlador.accion('registrar'));
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/confirmar`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'confirmar'), controlador.accion('confirmar'));
router.post(`${ID}/cancelar`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'cancelar'), controlador.accion('cancelar'));
router.post(`${ID}/asistio`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'asistio'), controlador.accion('asistio'));
router.post(`${ID}/no-asistio`, mw.permiso(modelo.modulo, 'GESTIONAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'noAsistio'), controlador.accion('noAsistio'));

// Métodos que esta tabla no admite → 405 con la alternativa
router.delete(ID, mw.noPermitido('Reservas: no se eliminan para conservar el historial; usa POST /api/reservas/:id_reserva/cancelar.', ALLOW));

module.exports = router;
