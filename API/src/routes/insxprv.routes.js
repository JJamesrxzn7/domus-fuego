/* =========================================================================
   RUTAS · Insumos por proveedor: /api/insxprv
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/insxprv.model');
const controlador = require('../controllers/insxprv.controller');

const router = Router();
const ID = '/:id_proveedor/:id_insumo';
const ALLOW = 'GET, POST, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', editar, mw.validarCuerpo(modelo, 'crear'), controlador.crear);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

// Métodos que esta tabla no admite → 405 con la alternativa
const sinEditar = mw.noPermitido('Insumos por proveedor: no se editan; quita el insumo y agrega el correcto.', ALLOW);
router.put(ID, sinEditar);
router.patch(ID, sinEditar);

module.exports = router;
