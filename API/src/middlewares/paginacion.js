/* =========================================================================
   ESLABÓN 5 · PAGINACIÓN (obligatoria en los GET de listas)
   Inyecta req.paginacion = { pagina, limite, salto }.
   - Por defecto: página 1, 20 registros.
   - El límite queda ESTRICTAMENTE en 100: si piden más, se entregan 100
     (y la cabecera X-Limite-Ajustado lo avisa). Acepta ?pagina=&limite= o
     sus equivalentes en inglés ?page=&limit=.
   ========================================================================= */
'use strict';

const config = require('../config');
const ErrorApi = require('../utils/ErrorApi');

function leerEntero(valor, nombre) {
  if (valor === undefined || valor === '') return undefined;
  if (!/^\d{1,6}$/.test(String(valor))) {
    throw ErrorApi.solicitud(`"${nombre}" debe ser un número entero positivo.`, { codigo: 'VALIDACION', campo: nombre });
  }
  return Number(valor);
}

function paginacion(req, res, next) {
  const { maximo, porDefecto } = config.paginacion;
  const pagina = Math.max(1, leerEntero(req.query.pagina ?? req.query.page, 'pagina') ?? 1);
  let limite = leerEntero(req.query.limite ?? req.query.limit, 'limite') ?? porDefecto;
  if (limite < 1) limite = 1;
  if (limite > maximo) {
    limite = maximo;
    res.set('X-Limite-Ajustado', String(maximo));
  }
  req.paginacion = { pagina, limite, salto: (pagina - 1) * limite };
  next();
}

module.exports = paginacion;
