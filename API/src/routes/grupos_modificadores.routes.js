/* =========================================================================
   RUTAS · Grupos de opciones: /api/grupos-modificadores
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/grupos_modificadores.model');
const controlador = require('../controllers/grupos_modificadores.controller');

const router = Router();
const ID = '/:id_grupo';
const ALLOW = 'GET, POST, PUT, PATCH, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, null), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', editar, mw.validarCuerpo(modelo, 'crear'), controlador.crear);
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

module.exports = router;
