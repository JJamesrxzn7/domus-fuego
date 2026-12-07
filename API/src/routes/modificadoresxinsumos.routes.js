/* =========================================================================
   RUTAS · Insumos por opción: /api/modificadoresxinsumos
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/modificadoresxinsumos.model');
const controlador = require('../controllers/modificadoresxinsumos.controller');

const router = Router();
const ID = '/:id_modificador/:id_insumo';
const ALLOW = 'GET, POST, PUT, PATCH, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', editar, mw.validarCuerpo(modelo, 'crear'), controlador.crear);
router.put(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'reemplazar'), controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.validarCuerpo(modelo, 'parcial'), controlador.actualizar);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

module.exports = router;
