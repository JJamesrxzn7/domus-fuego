/* =========================================================================
   RUTAS · Usuarios: /api/usuarios
   Cadena por ruta: auth (en routes/index.js) → permiso → validación →
   paginación (GET de listas) → hash de la clave → controlador.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelo = require('../models/usuarios.model');
const controlador = require('../controllers/usuarios.controller');

const router = Router();
const ID = '/:id_usuario';
const ALLOW = 'GET, POST, PUT, PATCH, DELETE';
const ver = mw.permiso(modelo.modulo, modelo.permisoVer);
const editar = mw.permiso(modelo.modulo, modelo.permisoEditar);

router.get('/', ver, mw.validarConsulta(modelo), mw.paginacion, controlador.listar);
// Lista corta { v, t, e } para los selectores de los formularios (antes de /:id).
router.get('/opciones', mw.permiso(modelo.modulo, modelo.permisoVer), mw.validarConsulta(modelo), controlador.opciones);
router.get(ID, ver, mw.validarId(modelo), controlador.obtener);
router.post('/', mw.permiso(modelo.modulo, 'ADMINISTRAR'), mw.validarAccion(modelo, 'registrar'), controlador.accion('registrar'));
router.put(ID, editar, mw.validarId(modelo), mw.permitirClave, mw.validarCuerpo(modelo, 'reemplazar'), mw.hashClaveUsuario, controlador.reemplazar);
router.patch(ID, editar, mw.validarId(modelo), mw.permitirClave, mw.validarCuerpo(modelo, 'parcial'), mw.hashClaveUsuario, controlador.actualizar);
router.delete(ID, editar, mw.validarId(modelo), controlador.eliminar);

// Procesos de negocio (procedimientos almacenados)
router.post(`${ID}/restablecer-clave`, mw.permiso(modelo.modulo, 'ADMINISTRAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'restablecerClave'), controlador.accion('restablecerClave'));
router.post(`${ID}/desbloquear`, mw.permiso(modelo.modulo, 'ADMINISTRAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'desbloquear'), controlador.accion('desbloquear'));
router.post(`${ID}/cerrar-sesiones`, mw.permiso(modelo.modulo, 'ADMINISTRAR'), mw.validarId(modelo), mw.validarAccion(modelo, 'cerrarSesiones'), controlador.accion('cerrarSesiones'));

module.exports = router;
