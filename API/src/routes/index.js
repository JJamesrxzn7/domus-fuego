/* =========================================================================
   ENRUTADOR PRINCIPAL /api
   - Públicas: GET /api/salud, /api/auth/login, /api/auth/registro.
   - GET /api (catálogo) y GET /api/tablero: con sesión.
   - Las 53 tablas: cada router pasa primero por el eslabón auth.
   ========================================================================= */
'use strict';

const { Router } = require('express');
const mw = require('../middlewares');
const modelos = require('../models');
const Database = require('../models/database');
const authRoutes = require('./auth.routes');
const tableroController = require('../controllers/tablero.controller');

const RECURSOS = [
  // Ventas
  ['facturas', require('./facturas.routes')],
  ['proxfac', require('./proxfac.routes')],
  ['proxfacxmod', require('./proxfacxmod.routes')],
  ['comandas', require('./comandas.routes')],
  ['proxcom', require('./proxcom.routes')],
  ['reservas', require('./reservas.routes')],
  ['clientes', require('./clientes.routes')],
  // Menú y recetas
  ['productos-menu', require('./productos_menu.routes')],
  ['recetas', require('./recetas.routes')],
  ['grupos-modificadores', require('./grupos_modificadores.routes')],
  ['modificadores', require('./modificadores.routes')],
  ['productosxgrupos', require('./productosxgrupos.routes')],
  ['modificadoresxinsumos', require('./modificadoresxinsumos.routes')],
  // Inventario
  ['insumos', require('./insumos.routes')],
  ['lotes-insumos', require('./lotes_insumos.routes')],
  ['movimientos-inventario', require('./movimientos_inventario.routes')],
  ['ajustes', require('./ajustes.routes')],
  ['insxaju', require('./insxaju.routes')],
  ['producciones', require('./producciones.routes')],
  ['recetas-subreceta', require('./recetas_subreceta.routes')],
  ['conversiones-um', require('./conversiones_um.routes')],
  // Compras
  ['compras', require('./compras.routes')],
  ['insxoc', require('./insxoc.routes')],
  ['recepciones', require('./recepciones.routes')],
  ['insxrec', require('./insxrec.routes')],
  ['proveedores', require('./proveedores.routes')],
  ['insxprv', require('./insxprv.routes')],
  // Talento humano
  ['empleados', require('./empleados.routes')],
  ['departamentos', require('./departamentos.routes')],
  ['cargos', require('./cargos.routes')],
  ['cargosxempleado', require('./cargosxempleado.routes')],
  ['cargas', require('./cargas.routes')],
  ['pagos', require('./pagos.routes')],
  ['pagxemp', require('./pagxemp.routes')],
  ['bonificaciones', require('./bonificaciones.routes')],
  ['bonxempxpag', require('./bonxempxpag.routes')],
  ['descuentos', require('./descuentos.routes')],
  ['desxempxpag', require('./desxempxpag.routes')],
  // Contabilidad
  ['asientos', require('./asientos.routes')],
  ['ctaxasi', require('./ctaxasi.routes')],
  ['cuentas', require('./cuentas.routes')],
  ['tipo-cuenta', require('./tipo_cuenta.routes')],
  ['centros-costos', require('./centros_costos.routes')],
  ['bancos', require('./bancos.routes')],
  // Seguridad
  ['usuarios', require('./usuarios.routes')],
  ['roles', require('./roles.routes')],
  ['usuariosxroles', require('./usuariosxroles.routes')],
  ['permisos', require('./permisos.routes')],
  ['rolesxpermisos', require('./rolesxpermisos.routes')],
  ['log-auditoria', require('./log_auditoria.routes')],
  // Configuración
  ['categorias', require('./categorias.routes')],
  ['unidades-medida', require('./unidades_medida.routes')],
  ['ciudades', require('./ciudades.routes')],
  ['parametros', require('./parametros.routes')],
];

const router = Router();

/** Estado del servicio y de la conexión a la base (lo usa Render). */
router.get('/salud', async (req, res) => {
  try {
    const ahora = await Database.obtener().probar();
    res.status(200).json({ ok: true, datos: { api: 'ok', base: 'ok', hora: ahora } });
  } catch {
    res.status(503).json({ ok: false, error: { codigo: 'BASE', mensaje: 'La base de datos no responde.' } });
  }
});

/** Catálogo de recursos: rutas, métodos y procesos disponibles. Solo con sesión:
    el mapa completo de la API no debe estar a la vista de cualquiera (OWASP A02). */
router.get('/', mw.auth(), (req, res) => {
  const recursos = Object.values(modelos).map((m) => ({
    ruta: `/api/${m.ruta}`,
    tabla: m.tabla,
    titulo: m.titulo,
    modulo: m.modulo,
    clave: m.pk,
    metodos: ['GET', ...(m.crear || m.acciones.registrar || m.acciones.inventarioInicial ? ['POST'] : []), ...(m.editar ? ['PUT', 'PATCH'] : []), ...(m.eliminar ? ['DELETE'] : [])],
    procesos: Object.entries(m.acciones).map(([nombre, a]) => ({ nombre, metodo: a.metodo.toUpperCase(), ruta: `/api/${m.ruta}${a.ruta === '/' ? '' : a.ruta}`, permiso: `${m.modulo}.${a.permiso}`, descripcion: a.descripcion })),
  }));
  res.status(200).json({ ok: true, datos: { nombre: 'API Domus Fuego', version: '1.0.0', total: recursos.length, recursos } });
});

router.use('/auth', authRoutes);

/** Indicadores del día para la pantalla de inicio (según los permisos del usuario). */
router.get('/tablero', mw.auth(), tableroController.indicadores);

for (const [ruta, rutasTabla] of RECURSOS) {
  router.use(`/${ruta}`, mw.auth(), rutasTabla);
}

module.exports = router;
