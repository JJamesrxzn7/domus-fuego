/* CONTROLADOR DEL TABLERO · GET /api/tablero → indicadores del día según los permisos. */
'use strict';

const TableroRepository = require('../repositories/tablero.repository');
const AuthRepository = require('../repositories/auth.repository');

const tableroController = {
  async indicadores(req, res) {
    const auth = AuthRepository.obtener();
    const puede = (modulo, accion = 'VER') => auth.tienePermiso(req.usuario.id, modulo, accion);
    const datos = await TableroRepository.obtener().indicadores(puede);
    res.status(200).json({ ok: true, datos });
  },
};

module.exports = tableroController;
