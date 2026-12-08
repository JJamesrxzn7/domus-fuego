/* =========================================================================
   DOMUS FUEGO ERP · Servicio de datos de DEMOSTRACIÓN
   Simula en el navegador la API que tendrá la base de datos, con el MISMO
   contrato (DF.api.*) para que luego solo se cambie este archivo por la
   conexión real. Aplica las reglas del esquema y del registro de recursos:
     - sesión con expiración por inactividad y bloqueo tras 5 intentos;
     - permisos por rol (roles, permisos y sus asignaciones de la base);
     - columnas de solo lectura, estados que permiten editar, documento padre;
     - validación de tipos, largos, obligatorios, listas y claves foráneas;
     - procesos (aprobar, anular, recibir…) y bitácora de auditoría.
   Los datos se guardan en este navegador (localStorage). NO es seguridad
   real: en producción todo esto lo hace PostgreSQL.
   ========================================================================= */
import DF from './df.js';
import CONFIG from './config.js';
import { ESQUEMA, ACCIONES_BD } from './esquema.js';
import DATOS_DEMO from './datos-demo.json';

/** Igual que la base (parche 17): cuánto falta, en su unidad, y dónde se repone. */
function textoCantidadBase(v, um) {
  let x = Number(v) || 0; let u = String(um || '').trim().toLowerCase();
  if (u === 'gr') { u = Math.abs(x) >= 1000 ? 'kg' : 'g'; if (u === 'kg') x /= 1000; }
  else if (u === 'ml') { u = Math.abs(x) >= 1000 ? 'L' : 'ml'; if (u === 'L') x /= 1000; }
  else if (u === 'uni') u = 'unid';
  return `${String(Math.round(x * 100) / 100).replace('.', ',')} ${u}`;
}
function faltaStock(ins, necesita, hay) {
  const um = ins.id_um_base;
  const donde = ins.ins_es_subreceta ? 'Prepara más en Inventario → Producción interna.' : 'Compra más en Compras → Órdenes de compra.';
  return `No hay suficiente "${String(ins.ins_descripcion).trim()}" en bodega: se necesitan ${textoCantidadBase(necesita, um)} y hay ${textoCantidadBase(hay, um)}. ${donde}`;
}

const CFG = CONFIG;
const CLAVE_BD = 'domus-erp-demo-v1';
const CLAVE_SESION = 'domus-erp-sesion';
const MAX_INTENTOS = 5;
const ESQ = ESQUEMA;
let bd = null;

/* =========================== DATOS =========================== */
function datosIniciales() {
  const d = DF.copia(DATOS_DEMO);
  d._claves = {};
  // Usuarios de demostración para probar distintos roles.
  const rol = (n) => d.roles.find((r) => r.rol_nombre === n).id_rol;
  const extra = [
    ['USR0000003', 'EMP0000004', 'gerente', 'GERENTE'],
    ['USR0000004', 'EMP0000002', 'cocina', 'COCINA'],
    ['USR0000005', 'EMP0000006', 'bodega', 'BODEGA'],
    ['USR0000006', 'EMP0000007', 'contador', 'CONTADOR'],
  ];
  for (const [id, emp, user, r] of extra) {
    if (!d.empleados.some((e) => e.id_empleado === emp) || d.usuarios.some((u) => u.usr_username === user)) continue;
    d.usuarios.push({ id_usuario: id, id_empleado: emp, auth_uid: null, usr_username: user, usr_intentosfallidos: 0, usr_ultimoacceso: null,
      usr_requierecambioclave: false, usr_fechacambioclave: null, estado_usr: 'ACT' });
    d.usuariosxroles.push({ id_usuario: id, id_rol: rol(r), estado_uxr: 'ACT' });
  }
  for (const u of d.usuarios) d._claves[u.id_usuario] = CFG.demo.clave;
  // La bitácora de ejemplo se generó en un instante: se reparte en las últimas horas para que sea legible.
  const base = Date.now();
  d.log_auditoria.forEach((l, i) => { l.log_fechahora = new Date(base - i * 97000).toISOString(); l.log_ip = l.log_ip || '127.0.0.1'; });
  d._secuencias = {};
  return d;
}

function cargar() {
  if (bd) return;
  const guardado = DF.almacen.leer('localStorage', CLAVE_BD);
  bd = guardado && guardado._version === CFG.demo.version ? guardado : null;
  if (!bd) {
    bd = datosIniciales();
    bd._version = CFG.demo.version;
    persistir();
  }
}
function persistir() {
  if (DF.almacen.guardar('localStorage', CLAVE_BD, bd)) return;
  // Sin espacio: se recorta la bitácora más antigua y se reintenta.
  bd.log_auditoria = bd.log_auditoria.slice(0, 300);
  DF.almacen.guardar('localStorage', CLAVE_BD, bd);
}

/* =========================== AUXILIARES =========================== */
const falla = (mensaje, pista, errores) => {
  const e = new DF.ErrorApi(mensaje, pista);
  if (errores) e.errores = errores;
  throw e;
};
const rec = (tabla) => ESQ[tabla] || falla('La sección solicitada no existe.', 'RECURSO');
const pk = (tabla) => rec(tabla).pk;
const igual = (a, b) => String(a ?? '').trim() === String(b ?? '').trim();
const esRo = (r, c) => c === 'user_id' || (r.ro || []).includes(c) || (r.rx && new RegExp(r.rx).test(c));
const colEstado = (tabla) => rec(tabla).columnas.find((c) => c.n.startsWith('estado_'))?.n || null;
const param = (clave) => bd.parametros.find((p) => p.par_clave === clave)?.par_valor ?? null;
const redondear = (n, d = 2) => Math.round((Number(n) + Number.EPSILON) * 10 ** d) / 10 ** d;
const hoy = () => DF.ahora().fecha;
const ahoraISO = () => new Date().toISOString();

function buscar(tabla, clave) {
  const cols = pk(tabla);
  return bd[tabla].find((f) => cols.every((c) => igual(f[c], clave[c]))) || null;
}
function clavePk(tabla, fila) {
  return Object.fromEntries(pk(tabla).map((c) => [c, fila[c]]));
}
function etiquetaDe(tabla, fila) {
  const et = rec(tabla).et || [];
  return et.map((c) => (fila[c] === null || fila[c] === undefined ? '' : String(fila[c]))).filter(Boolean).join(' · ');
}

/** Siguiente ID con el prefijo de la base: fn_generar_id('OC', ...) → OC00000002 */
function nuevoId(tabla, col) {
  const def = col.defecto || '';
  const m = /fn_generar_id\('([A-Z]+)'/.exec(def);
  if (!m) return null;
  const prefijo = m[1];
  const usados = bd[tabla].map((f) => Number(String(f[col.n]).slice(prefijo.length)) || 0);
  const sec = Math.max(bd._secuencias[tabla] || 0, ...usados, 0) + 1;
  bd._secuencias[tabla] = sec;
  return prefijo + String(sec).padStart(10 - prefijo.length, '0');
}

/** Valor por defecto de una columna según la expresión de PostgreSQL. */
function porDefecto(tabla, col, usuario) {
  const d = col.defecto;
  if (!d) return null;
  if (d.startsWith('fn_generar_id')) return nuevoId(tabla, col);
  if (d === 'now()') return ahoraISO();
  if (d === 'CURRENT_DATE') return hoy();
  if (d === 'fn_usuario_actual()') return usuario || null;
  if (d === 'true' || d === 'false') return d === 'true';
  const lit = /^'([^']*)'/.exec(d);
  if (lit) return lit[1];
  if (/^-?\d+(\.\d+)?$/.test(d)) return Number(d);
  return null;
}

/* ---------- Auditoría (lo mismo que hace el trigger en la base) ---------- */
function registrar(tabla, accion, anterior, nuevo) {
  const id = 'L' + String(Math.max(0, ...bd.log_auditoria.map((l) => Number(l.id_log.slice(1)) || 0)) + 1).padStart(9, '0');
  bd.log_auditoria.unshift({
    id_log: id, id_usuario: sesionActual()?.id_usuario || null, log_fechahora: ahoraISO(),
    log_tablaafectada: tabla.toUpperCase(), log_accion: accion, log_ip: '127.0.0.1',
    log_valoranterior: anterior ? DF.copia(anterior) : null, log_valornuevo: nuevo ? DF.copia(nuevo) : null,
  });
  if (bd.log_auditoria.length > 1500) bd.log_auditoria.length = 1500;
}
function accionAuditoria(tabla, antes, despues) {
  const ce = colEstado(tabla);
  if (ce && antes[ce] !== despues[ce]) {
    return { APR: 'UPDATE-APROBAR', ANU: 'UPDATE-ANULAR', REC: 'UPDATE-RECIBIR', ENT: 'UPDATE-ENTREGAR', ERR: 'UPDATE-ERROR' }[despues[ce]] || 'UPDATE';
  }
  return 'UPDATE';
}

/* ---------- Operaciones internas con auditoría ---------- */
function insertar(tabla, datos) {
  const usuario = sesionActual()?.id_usuario;
  const fila = {};
  for (const col of rec(tabla).columnas) {
    fila[col.n] = col.n in datos && datos[col.n] !== undefined ? datos[col.n] : porDefecto(tabla, col, usuario);
  }
  if (buscar(tabla, clavePk(tabla, fila))) falla('Ya existe un registro con ese código.', pk(tabla)[0]);
  bd[tabla].push(fila);
  registrar(tabla, 'INSERT', null, fila);
  return fila;
}
function actualizar(tabla, fila, cambios) {
  const antes = DF.copia(fila);
  Object.assign(fila, cambios);
  if (JSON.stringify(antes) !== JSON.stringify(fila)) registrar(tabla, accionAuditoria(tabla, antes, fila), antes, fila);
  return fila;
}
function borrar(tabla, fila) {
  bd[tabla].splice(bd[tabla].indexOf(fila), 1);
  registrar(tabla, 'DELETE', fila, null);
}

/* =========================== SESIÓN Y PERMISOS =========================== */
function sesionActual() {
  return DF.almacen.leer('sessionStorage', CLAVE_SESION);
}
function rolesDe(idUsuario) {
  return bd.usuariosxroles.filter((x) => x.id_usuario === idUsuario && x.estado_uxr === 'ACT')
    .map((x) => bd.roles.find((r) => r.id_rol === x.id_rol)).filter((r) => r && r.estado_rol === 'ACT');
}
function tienePermiso(idUsuario, modulo, accion) {
  const u = bd.usuarios.find((x) => x.id_usuario === idUsuario);
  if (!u || u.estado_usr !== 'ACT') return false;
  const roles = rolesDe(idUsuario);
  if (roles.some((r) => r.rol_nombre === 'ADMINISTRADOR')) return true;
  const ids = new Set(roles.map((r) => r.id_rol));
  return bd.rolesxpermisos.some((x) => ids.has(x.id_rol) && x.estado_rxp === 'ACT' &&
    bd.permisos.some((p) => p.id_permiso === x.id_permiso && p.estado_prm === 'ACT' && p.prm_modulo === modulo && p.prm_accion === accion));
}
function perfil(idUsuario) {
  const u = bd.usuarios.find((x) => x.id_usuario === idUsuario);
  const e = bd.empleados.find((x) => x.id_empleado === u.id_empleado);
  const roles = rolesDe(idUsuario);
  return {
    id_usuario: u.id_usuario, username: u.usr_username, id_empleado: e?.id_empleado,
    nombre: e ? `${e.emp_nombre1} ${e.emp_apellido1}` : u.usr_username,
    requiere_cambio_clave: u.usr_requierecambioclave,
    es_admin: roles.some((r) => r.rol_nombre === 'ADMINISTRADOR'),
    roles: roles.map((r) => r.rol_nombre).sort(),
  };
}

/** Valida la sesión (como fn_api_autenticar). */
function autenticar(permitirCambio) {
  cargar();
  const s = sesionActual();
  if (!s || !s.token) falla('Tu sesión terminó. Ingresa nuevamente.', 'SESION');
  const minutos = Number(param('SESION_MINUTOS_INACTIVIDAD')) || 30;
  if (Date.now() - s.ultimo > minutos * 60000) {
    DF.almacen.borrar('sessionStorage', CLAVE_SESION);
    falla('Tu sesión expiró por inactividad. Ingresa nuevamente.', 'SESION');
  }
  const u = bd.usuarios.find((x) => x.id_usuario === s.id_usuario);
  if (!u || u.estado_usr !== 'ACT' || (bd._cerradas || []).includes(s.token)) {
    DF.almacen.borrar('sessionStorage', CLAVE_SESION);
    falla('Tu sesión fue cerrada o tu usuario está inactivo. Ingresa nuevamente.', 'SESION');
  }
  if (u.usr_requierecambioclave && !permitirCambio) falla('Debes cambiar tu clave antes de continuar.', 'CAMBIO_CLAVE');
  s.ultimo = Date.now();
  DF.almacen.guardar('sessionStorage', CLAVE_SESION, s);
  return s.id_usuario;
}
function exigir(usuario, modulo, accion) {
  if (!tienePermiso(usuario, modulo, accion)) falla(`No tienes permiso para esta acción (${modulo} / ${accion}).`, 'PERMISO');
}

/* =========================== VALIDACIONES DE ESCRITURA =========================== */
function revisarPadre(r, fila) {
  if (!r.padre) return;
  const clave = Object.fromEntries(Object.entries(r.padre.fk).map(([h, p]) => [p, fila[h]]));
  const padre = buscar(r.padre.t, clave);
  if (!padre) falla('El documento al que pertenece esta línea no existe.');
  if (!r.padre.val.includes(padre[r.padre.col])) {
    falla(`El documento está ${(DF.estados[padre[r.padre.col]] || [''])[0].toLowerCase()}: ya no se pueden modificar sus líneas.`);
  }
}
function revisarFks(tabla, datos) {
  for (const col of rec(tabla).columnas) {
    if (!col.fk || datos[col.n] === null || datos[col.n] === undefined) continue;
    if (!bd[col.fk.t]?.some((f) => igual(f[col.fk.c], datos[col.n]))) falla('El valor elegido ya no existe. Actualiza la página y elige otro.', col.n);
  }
}
function revisarUnicos(tabla, fila, original) {
  for (const grupo of rec(tabla).unicos || []) {
    const choque = bd[tabla].find((f) => f !== original && grupo.every((c) => fila[c] !== null && igual(f[c], fila[c]) &&
      (typeof f[c] !== 'string' || DF.sinTildes(f[c]) === DF.sinTildes(fila[c]))));
    if (choque) falla('Ya existe un registro con ese dato. Revisa que no esté duplicado.', grupo[grupo.length - 1]);
  }
}
function proteger(tabla, usuario, fila, nuevo) {
  if (tabla === 'usuarios' && fila.id_usuario === usuario && (nuevo.estado_usr ?? 'ACT') !== 'ACT') falla('No puedes desactivar tu propio usuario.', 'estado_usr');
  if (tabla === 'roles' && fila.rol_nombre === 'ADMINISTRADOR' && ((nuevo.estado_rol ?? 'ACT') !== 'ACT' || (nuevo.rol_nombre ?? 'ADMINISTRADOR') !== 'ADMINISTRADOR')) {
    falla('El rol ADMINISTRADOR no se puede renombrar ni desactivar.', 'rol_nombre');
  }
  if (tabla === 'usuariosxroles' && fila.id_usuario === usuario && bd.roles.find((r) => r.id_rol === fila.id_rol)?.rol_nombre === 'ADMINISTRADOR' &&
    ((nuevo.estado_uxr ?? 'ACT') !== 'ACT' || (nuevo.id_rol ?? fila.id_rol) !== fila.id_rol)) {
    falla('No puedes quitarte tu propio rol de ADMINISTRADOR.', 'id_rol');
  }
  if (tabla === 'reservas' && nuevo.res_fecha && nuevo.res_fecha < hoy()) falla('La fecha de la reserva no puede ser anterior a hoy.', 'res_fecha');
}
/** Normaliza y valida con el esquema; lanza un error con todos los campos inválidos. */
function limpiarYValidar(tabla, datos, modo, actual) {
  const limpio = {};
  for (const [k, v] of Object.entries(datos || {})) {
    const col = DF.columna(tabla, k);
    if (!col) falla('Se recibió un campo que no existe.', k);
    limpio[k] = DF.normalizar(col, v);
  }
  const errores = DF.validarRegistro(tabla, limpio, modo, actual);
  const campos = Object.keys(errores);
  if (campos.length) falla(campos.length === 1 ? errores[campos[0]] : `Revisa ${campos.length} campos marcados.`, campos[0], errores);
  return limpio;
}

/* =========================== CÁLCULOS (lo que hacen los triggers) =========================== */
const IVA = () => Number(param('IVA_TARIFA')) || 0.15;
function recalcularCompra(id) {
  const c = buscar('compras', { id_compra: id });
  const sub = redondear(bd.insxoc.filter((l) => l.id_compra === id && l.estado_ixo !== 'ANU').reduce((s, l) => s + Number(l.ixo_subtotal), 0));
  Object.assign(c, { oc_subtotal: sub, oc_iva: redondear(sub * IVA()), oc_total: redondear(sub + sub * IVA()) });
}
/** Igual que fn_trg_cantidad_entera: en unidades, cajas, botellas o paquetes no hay media caja. */
function exigeEntera(cantidad, um, campo) {
  const u = buscar('unidades_medida', { id_unidad_medida: um });
  if (u && ['UNIDAD', 'EMPAQUE'].includes(u.um_tipo) && !Number.isInteger(Number(cantidad))) {
    falla(`En "${u.um_descripcion.toLowerCase()}" la cantidad va en números enteros (ej. 3, no 2.5).`, campo);
  }
}
function recalcularFactura(id) {
  const f = buscar('facturas', { id_factura: id });
  const sub = redondear(bd.proxfac.filter((l) => l.id_factura === id && l.estado_pxf !== 'ANU').reduce((s, l) => s + Number(l.pxf_subtotal), 0));
  const desc = Math.min(Number(f.fac_descuento) || 0, sub);
  const iva = redondear((sub - desc) * IVA());
  Object.assign(f, { fac_subtotal: sub, fac_descuento: desc, fac_iva: iva, fac_total: redondear(sub - desc + iva) });
}
function recalcularInsumo(id) {
  const ins = buscar('insumos', { id_insumo: id });
  if (!ins) return;
  const lotes = bd.lotes_insumos.filter((l) => l.id_insumo === id && l.estado_lot === 'ACT');
  const stock = lotes.reduce((s, l) => s + Number(l.lot_qty_disponible), 0);
  const valor = lotes.reduce((s, l) => s + Number(l.lot_qty_disponible) * Number(l.lot_costo_unitario), 0);
  ins.ins_stock_actual = redondear(stock);
  if (stock > 0) ins.ins_costo_promedio = redondear(valor / stock, 4);
}
function recalcularNomina(idPago, idEmp) {
  const x = buscar('pagxemp', { id_pago: idPago, id_empleado: idEmp });
  if (!x) return;
  const bon = bd.bonxempxpag.filter((b) => b.id_pago === idPago && b.id_empleado === idEmp && b.estado_bxe !== 'ANU').reduce((s, b) => s + Number(b.bxe_valor), 0);
  const des = bd.desxempxpag.filter((d) => d.id_pago === idPago && d.id_empleado === idEmp && d.estado_dxe !== 'ANU').reduce((s, d) => s + Number(d.dxe_valor), 0);
  Object.assign(x, { pxe_bonificaciones: redondear(bon), pxe_descuentos: redondear(des), pxe_valor_neto: redondear(Math.max(0, Number(x.pxe_sueldo) + bon - des)) });
}
function recalcularAsiento(id) {
  const a = buscar('asientos', { id_asiento: id });
  const l = bd.ctaxasi.filter((x) => x.id_asiento === id && x.estado_cxa !== 'ANU');
  Object.assign(a, { asi_total_debe: redondear(l.reduce((s, x) => s + Number(x.cxa_debe), 0)), asi_total_haber: redondear(l.reduce((s, x) => s + Number(x.cxa_haber), 0)) });
}
function factor(idInsumo, um) {
  const ins = buscar('insumos', { id_insumo: idInsumo });
  if (!ins) falla('El insumo no existe.', 'id_insumo');
  if (!um || um === ins.id_um_base) return 1;
  const c = bd.conversiones_um.find((x) => x.id_insumo === idInsumo && x.id_um_origen === um && x.id_um_destino === ins.id_um_base);
  if (!c) falla(`No hay conversión de ${um} a ${ins.id_um_base} para "${ins.ins_descripcion}". Regístrala en Conversiones de unidad.`, 'id_um_compra');
  return Number(c.factor_conversion);
}
/** Asiento automático (como fn_asiento_generar + fn_asiento_linea). */
function asientoAutomatico(descripcion, origen, documento, lineas) {
  const a = insertar('asientos', { asi_descripcion: descripcion.slice(0, 60), asi_origen: origen, asi_documento: documento, estado_asi: 'ABI' });
  let n = 0;
  for (const [paramCuenta, debe, haber] of lineas) {
    if (!(debe > 0) && !(haber > 0)) continue;
    insertar('ctaxasi', { id_asiento: a.id_asiento, cxa_linea: ++n, id_cuenta: param(paramCuenta), cxa_debe: redondear(debe || 0), cxa_haber: redondear(haber || 0), estado_cxa: 'ABI' });
  }
  recalcularAsiento(a.id_asiento);
  if (a.asi_total_debe === a.asi_total_haber && a.asi_total_debe > 0) {
    actualizar('asientos', a, { estado_asi: 'APR' });
    bd.ctaxasi.filter((x) => x.id_asiento === a.id_asiento).forEach((x) => (x.estado_cxa = 'APR'));
  }
  return a;
}
function crearLote(idInsumo, origen, cantidad, costo, caducidad, extra) {
  const lote = insertar('lotes_insumos', {
    id_insumo: idInsumo, lot_origen: origen, lot_qty_inicial: redondear(cantidad), lot_qty_disponible: redondear(cantidad),
    lot_costo_unitario: redondear(costo, 4), lot_fecha_caducidad: caducidad || null, lot_fecha_ingreso: hoy(), estado_lot: 'ACT', ...(extra || {}),
  });
  insertar('movimientos_inventario', { id_insumo: idInsumo, id_lote: lote.id_lote, mov_tipo: origen === 'PRD' ? 'PRP' : origen, mov_documento: extra?.documento || lote.id_lote, mov_cantidad: lote.lot_qty_inicial, mov_costo_unitario: lote.lot_costo_unitario });
  delete lote.documento;
  recalcularInsumo(idInsumo);
  return lote;
}

/* =========================== API PÚBLICA =========================== */
const pausa = () => DF.esperar(120 + Math.random() * 180);

async function ejecutar(fn) {
  await pausa();
  cargar();
  try {
    const r = fn();
    persistir();
    return DF.copia(r);
  } catch (e) {
    // Si falla, se descartan los cambios a medias (como el ROLLBACK de la base).
    bd = null;
    cargar();
    if (e instanceof DF.ErrorApi) throw e;
    console.error('[Domus ERP] Error inesperado en el servicio de demostración', e);
    throw new DF.ErrorApi('Ocurrió un error inesperado. Intenta de nuevo.', 'SERVIDOR', true);
  }
}

DF.api = {
  modo: 'demo',

  async login(usuario, clave) {
    await DF.esperar(350);
    cargar();
    const nombre = String(usuario || '').trim().toLowerCase();
    if (nombre.length < 3 || nombre.length > 50 || !clave || clave.length > 72) return { ok: false, mensaje: 'Usuario o clave incorrectos.' };
    const u = bd.usuarios.find((x) => x.usr_username === nombre);
    if (!u) {
      registrar('usuarios', 'LOGIN_FAIL', null, { username: nombre });
      persistir();
      return { ok: false, mensaje: 'Usuario o clave incorrectos.' };
    }
    const sesion = { id_usuario: u.id_usuario };
    DF.almacen.guardar('sessionStorage', CLAVE_SESION, sesion); // para que la bitácora sepa quién intentó
    let r;
    if (u.estado_usr === 'BLO') r = { ok: false, mensaje: 'Usuario bloqueado por intentos fallidos. Contacta al administrador.' };
    else if (u.estado_usr === 'INA') r = { ok: false, mensaje: 'Usuario inactivo.' };
    else if (bd._claves[u.id_usuario] !== clave) {
      u.usr_intentosfallidos += 1;
      if (u.usr_intentosfallidos >= MAX_INTENTOS) u.estado_usr = 'BLO';
      registrar('usuarios', 'LOGIN_FAIL', null, { intentos: u.usr_intentosfallidos });
      r = u.estado_usr === 'BLO'
        ? { ok: false, mensaje: 'Usuario bloqueado por intentos fallidos. Contacta al administrador.' }
        : { ok: false, mensaje: 'Usuario o clave incorrectos.', intentos_restantes: MAX_INTENTOS - u.usr_intentosfallidos };
    }
    if (r) {
      DF.almacen.borrar('sessionStorage', CLAVE_SESION);
      persistir();
      return r;
    }
    u.usr_intentosfallidos = 0;
    u.usr_ultimoacceso = ahoraISO();
    const bytes = new Uint8Array(32);
    crypto.getRandomValues(bytes);
    const token = [...bytes].map((b) => b.toString(16).padStart(2, '0')).join('');
    DF.almacen.guardar('sessionStorage', CLAVE_SESION, { token, id_usuario: u.id_usuario, ultimo: Date.now() });
    registrar('usuarios', 'LOGIN', null, null);
    persistir();
    return { ok: true, token, perfil: perfil(u.id_usuario) };
  },

  /** Ingreso directo con un usuario de demostración (sin clave). Solo existe en este modo. */
  async loginDemo(usuario) {
    cargar();
    return DF.api.login(usuario, bd._claves[bd.usuarios.find((u) => u.usr_username === usuario)?.id_usuario]);
  },

  async logout() {
    cargar();
    const s = sesionActual();
    if (s) registrar('usuarios', 'LOGOUT', null, null);
    persistir();
    DF.almacen.borrar('sessionStorage', CLAVE_SESION);
  },

  sesion: () => ejecutar(() => perfil(autenticar(true))),

  cambiarClave: (actual, nueva) => ejecutar(() => {
    const usr = autenticar(true);
    if (bd._claves[usr] !== actual) falla('La clave actual no es correcta.', 'clave_actual');
    const e = DF.validarClave(nueva);
    if (e) falla(e, 'clave_nueva');
    if (nueva === actual) falla('La nueva clave debe ser distinta de la actual.', 'clave_nueva');
    bd._claves[usr] = nueva;
    const u = bd.usuarios.find((x) => x.id_usuario === usr);
    actualizar('usuarios', u, { usr_requierecambioclave: false, usr_fechacambioclave: ahoraISO() });
    return { mensaje: 'Tu clave fue cambiada.' };
  }),

  /** Tablas que el usuario puede ver, con sus columnas y permisos. */
  esquema: () => ejecutar(() => {
    const usr = autenticar();
    const res = {};
    for (const [t, r] of Object.entries(ESQ)) {
      if (!tienePermiso(usr, r.m, r.v || 'VER')) continue;
      res[t] = {
        ...r, puede_escribir: tienePermiso(usr, r.m, r.e),
        acciones: Object.entries(ACCIONES_BD).filter(([, a]) => a.t === t && tienePermiso(usr, a.m, a.a)).map(([n]) => n),
      };
    }
    return res;
  }),

  listar: (tabla, opciones) => ejecutar(() => {
    const usr = autenticar();
    const r = rec(tabla);
    exigir(usr, r.m, r.v || 'VER');
    const op = opciones || {};
    const cols = r.columnas.map((c) => c.n);
    let filas = bd[tabla];

    const q = DF.sinTildes(String(op.buscar || '').trim().slice(0, 60));
    if (q) {
      const textos = r.columnas.filter((c) => ['varchar', 'bpchar', 'text'].includes(c.tipo)).map((c) => c.n);
      const fks = r.columnas.filter((c) => c.fk);
      filas = filas.filter((f) => textos.some((c) => DF.sinTildes(f[c]).includes(q)) ||
        fks.some((c) => { const ref = bd[c.fk.t]?.find((x) => igual(x[c.fk.c], f[c.n])); return ref && DF.sinTildes(etiquetaDe(c.fk.t, ref)).includes(q); }));
    }
    for (const [k, v] of Object.entries(op.filtros || {})) {
      // Igual que la API: lotes vencidos que siguen activos con saldo.
      if (tabla === 'lotes_insumos' && k === 'vencidos') {
        if (String(v) === 'true') filas = filas.filter((f) => f.estado_lot === 'ACT' && Number(f.lot_qty_disponible) > 0 && f.lot_fecha_caducidad && String(f.lot_fecha_caducidad).slice(0, 10) < hoy());
        continue;
      }
      if (!cols.includes(k)) falla('Filtro no válido.', k);
      if (v === null) filas = filas.filter((f) => f[k] === null);
      else if (Array.isArray(v)) filas = filas.filter((f) => v.some((x) => igual(f[k], x)));
      else filas = filas.filter((f) => igual(f[k], v));
    }
    if (r.f) {
      if (/^\d{4}-\d{2}-\d{2}$/.test(op.desde || '')) filas = filas.filter((f) => f[r.f] && String(f[r.f]).slice(0, 10) >= op.desde);
      if (/^\d{4}-\d{2}-\d{2}$/.test(op.hasta || '')) filas = filas.filter((f) => f[r.f] && String(f[r.f]).slice(0, 10) <= op.hasta);
    }
    let orden = op.orden, dir = op.dir === 'desc' ? -1 : 1;
    if (!cols.includes(orden)) {
      orden = (r.o || r.pk[0]).split(' ')[0];
      dir = / desc$/.test(r.o || '') ? -1 : 1;
    }
    const col = DF.columna(tabla, orden);
    const numerico = ['numeric', 'int2', 'int4', 'int8'].includes(col.tipo);
    filas = [...filas].sort((a, b) => {
      const x = a[orden], y = b[orden];
      if (x === null || x === undefined) return 1;
      if (y === null || y === undefined) return -1;
      return (numerico ? Number(x) - Number(y) : String(x).localeCompare(String(y), 'es', { numeric: true })) * dir;
    });
    const limite = Math.min(Math.max(Number(op.limite) || 25, 1), 100);
    const pagina = Math.max(Number(op.pagina) || 1, 1);
    const pag = filas.slice((pagina - 1) * limite, pagina * limite);

    const etiquetas = {};
    for (const c of r.columnas.filter((x) => x.fk)) {
      etiquetas[c.n] = {};
      for (const f of pag) {
        if (f[c.n] === null || f[c.n] === undefined) continue;
        const ref = bd[c.fk.t]?.find((x) => igual(x[c.fk.c], f[c.n]));
        if (ref) etiquetas[c.n][String(f[c.n]).trim()] = etiquetaDe(c.fk.t, ref);
      }
    }
    return { filas: pag, total: filas.length, pagina, limite, etiquetas };
  }),

  obtener: (tabla, clave) => ejecutar(() => {
    const usr = autenticar();
    const r = rec(tabla);
    exigir(usr, r.m, r.v || 'VER');
    const fila = buscar(tabla, clave || {});
    if (!fila) falla('El registro no existe o fue eliminado.', 'NO_EXISTE');
    const etiquetas = {};
    for (const c of r.columnas.filter((x) => x.fk && fila[x.n] !== null)) {
      const ref = bd[c.fk.t]?.find((x) => igual(x[c.fk.c], fila[c.n]));
      if (ref) etiquetas[c.n] = { [String(fila[c.n]).trim()]: etiquetaDe(c.fk.t, ref) };
    }
    if (tabla === 'log_auditoria') registrar('log_auditoria', 'SELECT', null, clave);
    return { fila, etiquetas };
  }),

  opciones: (tabla, buscarTexto, filtros, inactivos) => ejecutar(() => {
    autenticar();
    const r = rec(tabla);
    if (!r.et || r.pk.length !== 1) falla('Esta tabla no ofrece una lista de opciones.', 'RECURSO');
    const ce = colEstado(tabla);
    let filas = bd[tabla];
    if (ce && !inactivos) filas = filas.filter((f) => ['ACT', 'ABI', 'PEN', 'APR', 'CNF'].includes(f[ce]));
    for (const [k, v] of Object.entries(filtros || {})) filas = filas.filter((f) => igual(f[k], v));
    const q = DF.sinTildes(String(buscarTexto || '').trim());
    let res = filas.map((f) => ({ v: String(f[r.pk[0]]).trim(), t: etiquetaDe(tabla, f), e: ce ? f[ce] : null }));
    if (q) res = res.filter((o) => DF.sinTildes(o.t).includes(q));
    return res.sort((a, b) => a.t.localeCompare(b.t, 'es', { numeric: true })).slice(0, 200);
  }),

  guardar: (tabla, datos, clave) => ejecutar(() => {
    const usr = autenticar();
    const r = rec(tabla);
    exigir(usr, r.m, r.e);
    if (!datos || typeof datos !== 'object') falla('No se recibieron datos para guardar.');
    if (JSON.stringify(datos).length > 20000) falla('Los datos enviados son demasiado grandes.');

    if (!clave) {
      if (!r.c) falla('En esta sección los registros se crean desde su proceso, no manualmente.');
      const permitidos = {};
      for (const [k, v] of Object.entries(datos)) {
        const col = DF.columna(tabla, k);
        if (!col) falla('Se recibió un campo que no existe.', k);
        if (esRo(r, k) || (col.pk && col.por_defecto)) continue;
        permitidos[k] = v;
      }
      const limpio = limpiarYValidar(tabla, permitidos, 'crear');
      revisarFks(tabla, limpio);
      revisarPadre(r, limpio);
      proteger(tabla, usr, {}, limpio);
      const tentativa = { ...limpio };
      revisarUnicos(tabla, tentativa, null);
      const fila = insertar(tabla, limpio);
      return clavePk(tabla, fila);
    }

    if (!r.u) falla('Los registros de esta sección no se editan manualmente.');
    const actual = buscar(tabla, clave);
    if (!actual) falla('El registro no existe o fue eliminado.', 'NO_EXISTE');
    if (r.cond && !r.cond.val.includes(actual[r.cond.col])) {
      falla(`El registro está ${(DF.estados[actual[r.cond.col]] || [''])[0].toLowerCase()}: ya no se puede modificar.`);
    }
    revisarPadre(r, actual);
    const cambios = {};
    for (const [k, v] of Object.entries(datos)) {
      const col = DF.columna(tabla, k);
      if (!col) falla('Se recibió un campo que no existe.', k);
      if (esRo(r, k) || col.pk) continue;
      cambios[k] = v;
    }
    const limpio = limpiarYValidar(tabla, cambios, 'editar', actual);
    revisarFks(tabla, limpio);
    proteger(tabla, usr, actual, limpio);
    revisarUnicos(tabla, { ...actual, ...limpio }, actual);
    actualizar(tabla, actual, limpio);
    if (tabla === 'usuarios' && limpio.estado_usr && limpio.estado_usr !== 'ACT') cerrarSesionesDe(actual.id_usuario);
    return clavePk(tabla, actual);
  }),

  eliminar: (tabla, clave) => ejecutar(() => {
    const usr = autenticar();
    const r = rec(tabla);
    exigir(usr, r.m, r.e);
    if (!r.d) falla('Los registros de esta sección no se eliminan: se anulan desde su proceso.');
    const actual = buscar(tabla, clave);
    if (!actual) falla('El registro no existe o ya fue eliminado.', 'NO_EXISTE');
    if (r.d === 'est') {
      const ce = colEstado(tabla);
      proteger(tabla, usr, actual, { [ce]: 'INA' });
      actualizar(tabla, actual, { [ce]: 'INA' });
      if (tabla === 'usuarios') cerrarSesionesDe(actual.id_usuario);
      return 'inactivado';
    }
    revisarPadre(r, actual);
    if (tabla === 'proxfac' && actual.estado_pxf !== 'ABI') falla('Ese producto ya se envió a cocina o barra: para quitarlo, cancela su comanda.');
    // ¿Otro registro lo usa? (lo que en la base sería la restricción de clave foránea)
    for (const [t, m] of Object.entries(ESQ)) {
      for (const c of m.columnas) {
        if (c.fk && c.fk.t === tabla && pk(tabla).length === 1 && bd[t].some((f) => igual(f[c.n], actual[pk(tabla)[0]]))) {
          falla('No se puede eliminar porque otros registros lo usan. Puedes inactivarlo.');
        }
      }
    }
    borrar(tabla, actual);
    if (tabla === 'insxoc') recalcularCompra(actual.id_compra);
    if (tabla === 'proxfac') { bd.proxfacxmod = bd.proxfacxmod.filter((m) => !(m.id_factura === actual.id_factura && m.pxf_linea === actual.pxf_linea)); recalcularFactura(actual.id_factura); }
    if (tabla === 'bonxempxpag' || tabla === 'desxempxpag') recalcularNomina(actual.id_pago, actual.id_empleado);
    if (tabla === 'ctaxasi') recalcularAsiento(actual.id_asiento);
    return 'eliminado';
  }),

  accion: (nombre, parametros) => ejecutar(() => {
    const usr = autenticar();
    const def = ACCIONES_BD[nombre];
    if (!def) falla('La acción solicitada no existe.', 'RECURSO');
    exigir(usr, def.m, def.a);
    const p = {};
    for (const [k, v] of Object.entries(parametros || {})) p[k] = typeof v === 'string' ? v.trim() || null : v;
    return PROCESOS[nombre](p, usr);
  }),

  tablero: () => ejecutar(() => {
    const usr = autenticar();
    const h = hoy();
    const v = {};
    const puede = (m, a) => tienePermiso(usr, m, a || 'VER');
    if (puede('RESERVAS')) {
      v.reservas_hoy = bd.reservas.filter((r) => r.res_fecha === h && ['PEN', 'CNF'].includes(r.estado_res)).length;
      v.reservas_pendientes = bd.reservas.filter((r) => r.res_fecha >= h && r.estado_res === 'PEN').length;
      v.proximas_reservas = bd.reservas.filter((r) => r.res_fecha >= h && ['PEN', 'CNF'].includes(r.estado_res))
        .sort((a, b) => (a.res_fecha + a.res_hora).localeCompare(b.res_fecha + b.res_hora)).slice(0, 6);
    }
    if (puede('VENTAS')) {
      v.ventas_hoy = redondear(bd.facturas.filter((f) => f.estado_fac === 'APR' && DF.fecha(f.fac_fecha) === DF.fecha(h)).reduce((s, f) => s + Number(f.fac_total), 0));
      v.facturas_abiertas = bd.facturas.filter((f) => f.estado_fac === 'ABI').length;
    }
    if (puede('COMANDAS')) v.comandas_pendientes = bd.comandas.filter((c) => ['PEN', 'PRE'].includes(c.estado_com)).length;
    if (puede('INVENTARIO')) {
      v.insumos_bajo_minimo = bd.insumos.filter((i) => i.estado_ins === 'ACT' && Number(i.ins_stock_actual) < Number(i.ins_stock_minimo)).length;
      v.lotes_por_caducar = bd.lotes_insumos.filter((l) => l.estado_lot === 'ACT' && Number(l.lot_qty_disponible) > 0 && l.lot_fecha_caducidad && l.lot_fecha_caducidad >= h && l.lot_fecha_caducidad <= DF.sumarDias(h, 3)).length;
    }
    if (puede('COMPRAS')) v.compras_abiertas = bd.compras.filter((c) => c.estado_oc === 'ABI').length;
    if (puede('RECEPCIONES')) v.recepciones_pendientes = bd.recepciones.filter((r) => r.estado_rec === 'PEN').length;
    if (puede('CONTABILIDAD')) v.asientos_error = bd.asientos.filter((a) => a.estado_asi === 'ERR').length;
    if (puede('SEGURIDAD', 'AUDITAR')) {
      v.usuarios_bloqueados = bd.usuarios.filter((u) => u.estado_usr === 'BLO').length;
      v.ultimos_eventos = bd.log_auditoria.slice(0, 8).map((l) => ({ ...l, usr_username: bd.usuarios.find((u) => u.id_usuario === l.id_usuario)?.usr_username || null }));
    }
    return v;
  }),

  /** Vuelve a los datos de ejemplo (solo modo demostración). */
  restablecer() {
    DF.almacen.borrar('localStorage', CLAVE_BD);
    bd = null;
    cargar();
  },
};

function cerrarSesionesDe(idUsuario) {
  const s = sesionActual();
  bd._cerradas = bd._cerradas || [];
  if (s && s.id_usuario === idUsuario) bd._cerradas.push(s.token);
  bd._sesionesCerradas = (bd._sesionesCerradas || 0) + 1;
}

/* =========================== PROCESOS DE NEGOCIO =========================== */
const exigeDoc = (tabla, id, col, estados, verbo) => {
  const doc = buscar(tabla, { [pk(tabla)[0]]: id });
  if (!doc) falla('El documento no existe.');
  if (estados && !estados.includes(doc[col])) falla(`Solo se puede ${verbo} cuando está ${estados.map((e) => DF.estados[e][0].toLowerCase()).join(' o ')}.`);
  return doc;
};
const validarParametros = (tabla, p, campos, opcionales) => {
  const datos = {};
  for (const c of campos) if (c in p) datos[c] = p[c];
  const limpio = {};
  const errores = {};
  for (const c of campos) {
    const col = DF.columna(tabla, c);
    limpio[c] = DF.normalizar(col, datos[c]);
    const e = DF.validarCampo(col, limpio[c], (opcionales || []).includes(c) ? { obligatorio: false } : undefined);
    if (e) errores[c] = e;
  }
  const k = Object.keys(errores);
  if (k.length) falla(errores[k[0]], k[0], errores);
  revisarFks(tabla, limpio);
  return limpio;
};

const PROCESOS = {
  /* ---------------- COMPRAS ---------------- */
  compra_crear(p) {
    const d = validarParametros('compras', { ...p, id_proveedor: p.id_proveedor }, ['id_proveedor', 'oc_fechaentrega']);
    if (!d.id_proveedor) falla('Elige el proveedor.', 'id_proveedor', { id_proveedor: 'Elige el proveedor.' });
    if (buscar('proveedores', { id_proveedor: d.id_proveedor }).estado_prv !== 'ACT') falla('El proveedor está inactivo.', 'id_proveedor');
    if (d.oc_fechaentrega && String(d.oc_fechaentrega).slice(0, 10) < hoy()) falla('La entrega no puede ser en el pasado.', 'oc_fechaentrega');
    const c = insertar('compras', { id_proveedor: d.id_proveedor, oc_fechaentrega: d.oc_fechaentrega || null });
    return { id: c.id_compra, mensaje: 'Orden de compra creada. Agrega los insumos.' };
  },
  compra_agregar_insumo(p) {
    const oc = exigeDoc('compras', p.id_compra, 'estado_oc', ['ABI'], 'agregar insumos');
    const d = validarParametros('insxoc', p, ['id_insumo', 'ixo_cantidad', 'ixo_valor', 'id_um_compra'], ['id_um_compra']);
    const ins = buscar('insumos', { id_insumo: d.id_insumo });
    if (ins.estado_ins !== 'ACT') falla('El insumo está inactivo.', 'id_insumo');
    if (!(bd.insxprv || []).some((x) => x.id_proveedor === oc.id_proveedor && x.id_insumo === d.id_insumo)) {
      falla('Este proveedor no ofrece ese insumo. Agrégalo en la ficha del proveedor ("Insumos que ofrece") o pídelo a otro proveedor.', 'id_insumo');
    }
    const um = d.id_um_compra || ins.id_um_base;
    factor(d.id_insumo, um);
    exigeEntera(d.ixo_cantidad, um, 'ixo_cantidad');
    const linea = buscar('insxoc', { id_compra: p.id_compra, id_insumo: d.id_insumo });
    const valores = { id_um_compra: um, ixo_cantidad: d.ixo_cantidad, ixo_valor: d.ixo_valor, ixo_subtotal: redondear(d.ixo_cantidad * d.ixo_valor) };
    if (linea) actualizar('insxoc', linea, valores);
    else insertar('insxoc', { id_compra: p.id_compra, id_insumo: d.id_insumo, ...valores });
    recalcularCompra(p.id_compra);
    return { mensaje: linea ? 'El insumo ya estaba en la orden: se actualizó la cantidad y el valor.' : 'Insumo agregado a la orden.' };
  },
  compra_aprobar(p) {
    const c = exigeDoc('compras', p.id_compra, 'estado_oc', ['ABI'], 'aprobar');
    const lineas = bd.insxoc.filter((l) => l.id_compra === c.id_compra && l.estado_ixo !== 'ANU');
    if (!lineas.length) falla('La orden no tiene insumos. Agrega al menos uno antes de aprobarla.');
    lineas.forEach((l) => actualizar('insxoc', l, { estado_ixo: 'APR' }));
    actualizar('compras', c, { estado_oc: 'APR' });
    const rc = insertar('recepciones', { id_compra: c.id_compra, rec_descripcion: 'Recepción de ' + c.id_compra, rec_num_produc: lineas.length, estado_rec: 'PEN' });
    lineas.forEach((l) => insertar('insxrec', { id_recibo: rc.id_recibo, id_insumo: l.id_insumo, id_um_compra: l.id_um_compra, ixr_cantidad: l.ixo_cantidad, ixr_qty_recibida: 0, estado_ixr: 'PEN' }));
    asientoAutomatico('Compra ' + c.id_compra, 'COM', c.id_compra, [['CTA_INVENTARIO', c.oc_subtotal, 0], ['CTA_IVA_COMPRAS', c.oc_iva, 0], ['CTA_PROVEEDORES', 0, c.oc_total]]);
    return { mensaje: `Orden aprobada. Se generó la recepción ${rc.id_recibo} para bodega y el asiento contable.` };
  },
  compra_anular(p) {
    const c = exigeDoc('compras', p.id_compra, 'estado_oc', ['ABI'], 'anular');
    bd.insxoc.filter((l) => l.id_compra === c.id_compra).forEach((l) => actualizar('insxoc', l, { estado_ixo: 'ANU' }));
    actualizar('compras', c, { estado_oc: 'ANU' });
    return { mensaje: 'Orden de compra anulada.' };
  },
  /* ---------------- RECEPCIONES ---------------- */
  recepcion_registrar_linea(p) {
    exigeDoc('recepciones', p.id_recibo, 'estado_rec', ['PEN'], 'registrar cantidades');
    const l = buscar('insxrec', { id_recibo: p.id_recibo, id_insumo: p.id_insumo });
    if (!l) falla('El insumo no pertenece a esta recepción.');
    const d = validarParametros('insxrec', p, ['ixr_qty_recibida', 'ixr_lote_proveedor', 'ixr_fecha_caducidad', 'ixr_motivo']);
    if (d.ixr_qty_recibida === null) falla('Indica la cantidad recibida.', 'ixr_qty_recibida', { ixr_qty_recibida: 'Indica la cantidad recibida.' });
    exigeEntera(d.ixr_qty_recibida, l.id_um_compra, 'ixr_qty_recibida');
    if (d.ixr_qty_recibida > Number(l.ixr_cantidad)) falla(`No puede superar lo solicitado (${l.ixr_cantidad}).`, 'ixr_qty_recibida');
    if (d.ixr_qty_recibida < Number(l.ixr_cantidad) && !d.ixr_motivo) falla('Indica el motivo de la diferencia con lo solicitado.', 'ixr_motivo', { ixr_motivo: 'Indica el motivo de la diferencia.' });
    if (d.ixr_fecha_caducidad && d.ixr_fecha_caducidad < hoy()) falla('No se puede recibir un lote ya caducado.', 'ixr_fecha_caducidad');
    actualizar('insxrec', l, d);
    return { mensaje: 'Cantidad recibida registrada.' };
  },
  recepcion_recibir(p) {
    const r = exigeDoc('recepciones', p.id_recibo, 'estado_rec', ['PEN'], 'confirmar');
    const lineas = bd.insxrec.filter((l) => l.id_recibo === r.id_recibo && l.estado_ixr === 'PEN');
    const faltan = lineas.filter((l) => !(Number(l.ixr_qty_recibida) > 0) && !String(l.ixr_motivo ?? '').trim())
      .map((l) => buscar('insumos', { id_insumo: l.id_insumo })?.ins_descripcion).sort();
    if (faltan.length) falla(`Falta registrar lo recibido de: ${faltan.join(', ')}. Si algo no llegó, regístralo con 0 y el motivo.`);
    const recibidas = lineas.filter((l) => Number(l.ixr_qty_recibida) > 0);
    if (!recibidas.length) falla('No llegó ningún insumo: en vez de confirmar la recepción, cancélala.');
    for (const l of recibidas) {
      const ins = buscar('insumos', { id_insumo: l.id_insumo });
      if (ins.ins_es_perecedero && !l.ixr_fecha_caducidad) falla(`"${ins.ins_descripcion}" es perecedero: registra su fecha de caducidad.`);
      const f = factor(l.id_insumo, l.id_um_compra);
      const oc = buscar('insxoc', { id_compra: r.id_compra, id_insumo: l.id_insumo });
      crearLote(l.id_insumo, 'REC', Number(l.ixr_qty_recibida) * f, Number(oc?.ixo_valor || 0) / f, l.ixr_fecha_caducidad,
        { id_recibo: r.id_recibo, lot_codigo_proveedor: l.ixr_lote_proveedor, documento: r.id_recibo });
    }
    lineas.forEach((l) => actualizar('insxrec', l, { estado_ixr: Number(l.ixr_qty_recibida) > 0 ? 'REC' : 'CAN' }));
    actualizar('recepciones', r, { estado_rec: 'REC', rec_num_produc: recibidas.length, rec_fechahora: ahoraISO() });
    return { mensaje: `Recepción confirmada: ${recibidas.length} insumo(s) ingresaron a bodega.` };
  },
  recepcion_cancelar(p) {
    const r = exigeDoc('recepciones', p.id_recibo, 'estado_rec', ['PEN'], 'cancelar');
    bd.insxrec.filter((l) => l.id_recibo === r.id_recibo).forEach((l) => actualizar('insxrec', l, { estado_ixr: 'CAN' }));
    actualizar('recepciones', r, { estado_rec: 'CAN' });
    return { mensaje: 'Recepción cancelada.' };
  },
  /* ---------------- INVENTARIO ---------------- */
  inventario_inicial(p) {
    const d = validarParametros('lotes_insumos', p, ['id_insumo', 'lot_qty_inicial', 'lot_costo_unitario', 'lot_fecha_caducidad']);
    if (!d.id_insumo) falla('Elige el insumo.', 'id_insumo', { id_insumo: 'Elige el insumo.' });
    if (d.lot_fecha_caducidad && d.lot_fecha_caducidad < hoy()) falla('La caducidad no puede estar en el pasado.', 'lot_fecha_caducidad');
    const l = crearLote(d.id_insumo, 'INI', d.lot_qty_inicial, d.lot_costo_unitario, d.lot_fecha_caducidad);
    return { id: l.id_lote, mensaje: 'Lote de inventario inicial registrado.' };
  },
  ajuste_agregar_lote(p) {
    exigeDoc('ajustes', p.id_ajuste, 'estado_aju', ['ABI'], 'agregar lotes');
    const d = validarParametros('insxaju', p, ['id_lote', 'ixa_cantidad', 'ixa_tipo_motivo', 'ixa_observacion']);
    const lote = buscar('lotes_insumos', { id_lote: d.id_lote });
    if (d.ixa_cantidad > 0 && d.ixa_tipo_motivo !== 'CONTEO') falla('Solo las diferencias de conteo pueden ser positivas.', 'ixa_cantidad');
    if (d.ixa_cantidad < 0 && -d.ixa_cantidad > Number(lote.lot_qty_disponible)) falla(`El lote solo tiene ${lote.lot_qty_disponible} disponibles.`, 'ixa_cantidad');
    const linea = buscar('insxaju', { id_ajuste: p.id_ajuste, id_lote: d.id_lote });
    const valores = { id_insumo: lote.id_insumo, ixa_cantidad: d.ixa_cantidad, ixa_tipo_motivo: d.ixa_tipo_motivo, ixa_observacion: d.ixa_observacion };
    if (linea) actualizar('insxaju', linea, valores);
    else insertar('insxaju', { id_ajuste: p.id_ajuste, id_lote: d.id_lote, ...valores });
    return { mensaje: 'Lote agregado al ajuste.' };
  },
  ajuste_aprobar(p) {
    const a = exigeDoc('ajustes', p.id_ajuste, 'estado_aju', ['ABI'], 'aprobar');
    const lineas = bd.insxaju.filter((l) => l.id_ajuste === a.id_ajuste);
    if (!lineas.length) falla('El ajuste no tiene lotes. Agrega al menos uno.');
    let perdida = 0;
    for (const l of lineas) {
      const lote = buscar('lotes_insumos', { id_lote: l.id_lote });
      const saldo = redondear(Number(lote.lot_qty_disponible) + Number(l.ixa_cantidad));
      if (saldo < 0) falla(`El lote ${lote.id_lote} ya no tiene suficiente cantidad para este ajuste.`);
      actualizar('lotes_insumos', lote, { lot_qty_disponible: saldo, estado_lot: saldo === 0 ? 'AGO' : lote.estado_lot });
      insertar('movimientos_inventario', { id_insumo: l.id_insumo, id_lote: l.id_lote, mov_tipo: 'AJU', mov_documento: a.id_ajuste, mov_cantidad: Number(l.ixa_cantidad), mov_costo_unitario: lote.lot_costo_unitario });
      actualizar('insxaju', l, { estado_ixa: 'APR', ixa_qty_ajustada: saldo });
      if (l.ixa_cantidad < 0) perdida += -l.ixa_cantidad * Number(lote.lot_costo_unitario);
      recalcularInsumo(l.id_insumo);
    }
    actualizar('ajustes', a, { estado_aju: 'APR', aju_num_produc: lineas.length });
    if (perdida > 0) asientoAutomatico('Ajuste ' + a.id_ajuste, 'AJU', a.id_ajuste, [['CTA_PERDIDA_INVENTARIO', perdida, 0], ['CTA_INVENTARIO', 0, perdida]]);
    return { mensaje: 'Ajuste aprobado: el inventario fue actualizado.' };
  },
  ajuste_anular(p) {
    const a = exigeDoc('ajustes', p.id_ajuste, 'estado_aju', ['ABI'], 'anular');
    bd.insxaju.filter((l) => l.id_ajuste === a.id_ajuste).forEach((l) => actualizar('insxaju', l, { estado_ixa: 'ANU' }));
    actualizar('ajustes', a, { estado_aju: 'ANU' });
    return { mensaje: 'Ajuste anulado.' };
  },
  produccion_crear(p) {
    const d = validarParametros('producciones', p, ['id_insumo', 'prd_cantidad', 'id_empleado', 'prd_fecha_caducidad', 'prd_observacion']);
    const ins = buscar('insumos', { id_insumo: d.id_insumo });
    if (!ins || !ins.ins_es_subreceta || ins.estado_ins !== 'ACT') falla('Elige una sub-receta activa.', 'id_insumo');
    if (d.prd_fecha_caducidad && d.prd_fecha_caducidad < hoy()) falla('La caducidad no puede estar en el pasado.', 'prd_fecha_caducidad');
    const pr = insertar('producciones', d);
    return { id: pr.id_produccion, mensaje: 'Producción registrada. Apruébala para mover el inventario.' };
  },
  produccion_aprobar(p) {
    const pr = exigeDoc('producciones', p.id_produccion, 'estado_prd', ['ABI'], 'aprobar');
    const ins = buscar('insumos', { id_insumo: pr.id_insumo });
    const tandas = Number(pr.prd_cantidad) / Number(ins.ins_rendimiento_receta || 1);
    let costo = 0;
    for (const ing of bd.recetas_subreceta.filter((r) => r.id_subreceta === pr.id_insumo)) {
      let falta = redondear(Number(ing.rsu_cantidad) * tandas / (1 - Number(ing.rsu_porcentaje_merma) / 100));
      const lotes = bd.lotes_insumos.filter((l) => l.id_insumo === ing.id_insumo && l.estado_lot === 'ACT' && Number(l.lot_qty_disponible) > 0)
        .sort((a, b) => String(a.lot_fecha_caducidad || '9999').localeCompare(String(b.lot_fecha_caducidad || '9999')));
      const disponible = lotes.reduce((s, l) => s + Number(l.lot_qty_disponible), 0);
      if (disponible < falta) falla(faltaStock(buscar('insumos', { id_insumo: ing.id_insumo }), falta, disponible));
      for (const l of lotes) {
        if (falta <= 0) break;
        const usa = Math.min(falta, Number(l.lot_qty_disponible));
        const saldo = redondear(Number(l.lot_qty_disponible) - usa);
        actualizar('lotes_insumos', l, { lot_qty_disponible: saldo, estado_lot: saldo === 0 ? 'AGO' : 'ACT' });
        insertar('movimientos_inventario', { id_insumo: l.id_insumo, id_lote: l.id_lote, mov_tipo: 'PRC', mov_documento: pr.id_produccion, mov_cantidad: -redondear(usa), mov_costo_unitario: l.lot_costo_unitario });
        costo += usa * Number(l.lot_costo_unitario);
        falta = redondear(falta - usa);
      }
      recalcularInsumo(ing.id_insumo);
    }
    actualizar('producciones', pr, { estado_prd: 'APR', prd_costo_total: redondear(costo) });
    crearLote(pr.id_insumo, 'PRD', Number(pr.prd_cantidad), costo / Number(pr.prd_cantidad), pr.prd_fecha_caducidad, { id_produccion: pr.id_produccion, documento: pr.id_produccion });
    return { mensaje: 'Producción aprobada: se descontaron los ingredientes y se creó el lote.' };
  },
  produccion_anular(p) {
    const pr = exigeDoc('producciones', p.id_produccion, 'estado_prd', ['ABI'], 'anular');
    actualizar('producciones', pr, { estado_prd: 'ANU' });
    return { mensaje: 'Producción anulada.' };
  },
  /* ---------------- VENTAS ---------------- */
  factura_crear(p, usr) {
    const d = validarParametros('facturas', p, ['id_cliente', 'fac_formapago', 'fac_descripcion'], ['id_cliente', 'fac_formapago']);
    const u = bd.usuarios.find((x) => x.id_usuario === usr);
    const f = insertar('facturas', { id_cliente: d.id_cliente || param('CLIENTE_CONSUMIDOR_FINAL'), id_empleado: u.id_empleado, fac_formapago: d.fac_formapago || 'EFECTIVO', fac_descripcion: d.fac_descripcion });
    return { id: f.id_factura, mensaje: 'Cuenta abierta. Agrega los productos y envíalos a cocina/barra.' };
  },
  factura_agregar_producto(p) {
    exigeDoc('facturas', p.id_factura, 'estado_fac', ['ABI'], 'agregar productos');
    const cant = Number(p.pxf_cantidad);
    if (!Number.isInteger(cant) || cant < 1 || cant > 99) falla('La cantidad debe estar entre 1 y 99.', 'pxf_cantidad', { pxf_cantidad: 'La cantidad debe estar entre 1 y 99.' });
    const pro = buscar('productos_menu', { id_producto: p.id_producto });
    if (!pro || pro.estado_prod !== 'ACT') falla('Elige un producto activo.', 'id_producto', { id_producto: 'Elige un producto activo.' });
    const mods = Array.isArray(p.modificadores) ? p.modificadores : [];
    const grupos = bd.productosxgrupos.filter((g) => g.id_producto === pro.id_producto).map((g) => buscar('grupos_modificadores', { id_grupo: g.id_grupo })).filter((g) => g && g.estado_gmo === 'ACT');
    for (const m of mods) {
      const mod = buscar('modificadores', { id_modificador: m });
      if (!mod || mod.estado_mod !== 'ACT' || !grupos.some((g) => g.id_grupo === mod.id_grupo)) falla('Hay opciones que no aplican a este producto.');
    }
    for (const g of grupos) {
      const n = mods.filter((m) => buscar('modificadores', { id_modificador: m }).id_grupo === g.id_grupo).length;
      if (n < g.gmo_min_seleccion || n > g.gmo_max_seleccion) falla(`"${g.gmo_nombre}": elige entre ${g.gmo_min_seleccion} y ${g.gmo_max_seleccion} opción(es).`, 'grupo_' + g.id_grupo);
    }
    if (p.pxf_observacion && String(p.pxf_observacion).length > 150) falla('La observación puede tener máximo 150 caracteres.', 'pxf_observacion');
    const extra = mods.reduce((s, m) => s + Number(buscar('modificadores', { id_modificador: m }).mod_precio_extra), 0);
    const linea = Math.max(0, ...bd.proxfac.filter((l) => l.id_factura === p.id_factura).map((l) => l.pxf_linea)) + 1;
    const precio = redondear(Number(pro.pro_precio_venta) + extra);
    insertar('proxfac', { id_factura: p.id_factura, pxf_linea: linea, id_producto: pro.id_producto, pxf_cantidad: cant, pxf_precio: precio, pxf_subtotal: redondear(precio * cant), pxf_observacion: p.pxf_observacion || null, estado_pxf: 'ABI' });
    mods.forEach((m) => insertar('proxfacxmod', { id_factura: p.id_factura, pxf_linea: linea, id_modificador: m, pfm_precio_extra: buscar('modificadores', { id_modificador: m }).mod_precio_extra }));
    recalcularFactura(p.id_factura);
    return { id: linea, mensaje: `${pro.pro_descripcion} agregado.` };
  },
  factura_descuento(p) {
    const f = exigeDoc('facturas', p.id_factura, 'estado_fac', ['ABI'], 'aplicar descuentos');
    const v = Number(p.valor);
    const pct = p.es_porcentaje === true || p.es_porcentaje === 'true';
    if (!Number.isFinite(v) || v < 0 || (pct && v > 100)) falla(pct ? 'El porcentaje va de 0 a 100.' : 'El descuento no es válido.', 'valor', { valor: 'Valor no válido.' });
    const descuento = redondear(pct ? f.fac_subtotal * v / 100 : v);
    if (!(Number(f.fac_subtotal) > 0)) falla('Agrega productos antes de aplicar un descuento.');
    if (descuento >= Number(f.fac_subtotal)) falla('El descuento no puede cubrir todo el subtotal: la factura quedaría en $0.', 'valor', { valor: 'Debe ser menor que el subtotal.' });
    actualizar('facturas', f, { fac_descuento: descuento });
    recalcularFactura(f.id_factura);
    return { mensaje: 'Descuento aplicado.' };
  },
  factura_enviar(p) {
    const f = exigeDoc('facturas', p.id_factura, 'estado_fac', ['ABI'], 'enviar a cocina/barra');
    const nuevas = bd.proxfac.filter((l) => l.id_factura === f.id_factura && l.estado_pxf === 'ABI');
    if (!nuevas.length) falla('No hay productos nuevos para enviar.');
    nuevas.forEach((l) => actualizar('proxfac', l, { estado_pxf: 'APR' }));
    let creadas = 0;
    for (const area of ['COC', 'BAR']) {
      const items = nuevas.filter((l) => { const pr = buscar('productos_menu', { id_producto: l.id_producto }); return pr.pro_requiere_preparacion && pr.pro_area_preparacion === area; });
      if (!items.length) continue;
      const ronda = bd.comandas.filter((c) => c.id_factura === f.id_factura && c.com_area === area).length + 1;
      const desc = `${area === 'COC' ? 'Cocina' : 'Barra'} · ${f.fac_descripcion || f.id_factura}${ronda > 1 ? ' · ronda ' + ronda : ''}`.slice(0, 60);
      const c = insertar('comandas', { id_factura: f.id_factura, com_area: area, com_descripcion: desc, com_num_produc: items.length, estado_com: 'PEN' });
      items.forEach((l) => insertar('proxcom', { id_comanda: c.id_comanda, id_factura: f.id_factura, pxf_linea: l.pxf_linea, id_producto: l.id_producto, pxc_cantidad: l.pxf_cantidad, estado_pxc: 'PEN' }));
      creadas++;
    }
    return { mensaje: creadas ? `Enviado: ${creadas === 2 ? 'comandas para cocina y barra' : 'comanda creada'}.` : 'Enviado (sin preparación: no requiere comanda).' };
  },
  factura_aprobar(p) {
    const f = exigeDoc('facturas', p.id_factura, 'estado_fac', ['ABI'], 'cobrar');
    const lineas = bd.proxfac.filter((l) => l.id_factura === f.id_factura && l.estado_pxf !== 'ANU');
    if (!lineas.length) falla('La factura no tiene productos.');
    if (lineas.some((l) => l.estado_pxf === 'ABI')) falla('Hay productos sin enviar a cocina o barra: envíalos o quítalos antes de cobrar.');
    if (!(Number(f.fac_total) > 0)) falla('El total de la factura es $0: no se puede cobrar.');
    const d = validarParametros('facturas', p, ['id_cliente', 'fac_formapago'], ['id_cliente', 'fac_formapago']);
    actualizar('facturas', f, { id_cliente: d.id_cliente || f.id_cliente, fac_formapago: d.fac_formapago || f.fac_formapago, fac_fecha: ahoraISO(), estado_fac: 'APR' });
    const cuenta = f.fac_formapago === 'CREDITO' ? 'CTA_CLIENTES' : f.fac_formapago === 'EFECTIVO' ? 'CTA_CAJA' : 'CTA_BANCOS';
    asientoAutomatico('Venta ' + f.id_factura, 'VEN', f.id_factura, [[cuenta, f.fac_total, 0], ['CTA_VENTAS', 0, f.fac_subtotal - f.fac_descuento], ['CTA_IVA_VENTAS', 0, f.fac_iva]]);
    return { mensaje: 'Cuenta cobrada: factura aprobada y asiento contable creado.' };
  },
  factura_anular(p) {
    const f = exigeDoc('facturas', p.id_factura, 'estado_fac', ['ABI'], 'anular');
    if (bd.proxfac.some((l) => l.id_factura === f.id_factura && l.estado_pxf === 'APR')) falla('Ya se enviaron productos a cocina o barra: la cuenta se cobra. Si algo no se sirvió, cancela su comanda.');
    bd.proxfac.filter((l) => l.id_factura === f.id_factura).forEach((l) => actualizar('proxfac', l, { estado_pxf: 'ANU' }));
    actualizar('facturas', f, { estado_fac: 'ANU' });
    return { mensaje: 'Cuenta anulada.' };
  },
  /* ---------------- COMANDAS ---------------- */
  comanda_preparar: (p) => cambiarComanda(p.id_comanda, 'PRE', ['PEN'], 'Comanda en preparación.'),
  comanda_entregar: (p) => cambiarComanda(p.id_comanda, 'ENT', ['PEN', 'PRE'], 'Comanda entregada.'),
  comanda_cancelar: (p) => cambiarComanda(p.id_comanda, 'CAN', ['PEN', 'PRE'], 'Comanda cancelada.'),
  /* ---------------- RESERVAS ---------------- */
  reserva_crear(p) {
    const d = validarParametros('reservas', p, ['res_nombre_contacto', 'res_telefono', 'res_fecha', 'res_hora', 'res_num_personas', 'res_ocasion', 'res_observaciones', 'res_mail', 'res_origen']);
    const errores = {};
    if (!d.res_nombre_contacto) errores.res_nombre_contacto = 'Escribe el nombre de contacto.';
    if (!d.res_telefono) errores.res_telefono = 'Escribe el teléfono.';
    if (!d.res_fecha) errores.res_fecha = 'Elige la fecha.';
    else if (d.res_fecha < hoy()) errores.res_fecha = 'La fecha no puede estar en el pasado.';
    else if (d.res_fecha > DF.sumarDias(hoy(), 60)) errores.res_fecha = 'Se aceptan reservas hasta 60 días adelante.';
    if (!d.res_hora) errores.res_hora = 'Elige la hora.';
    else if (d.res_fecha === hoy() && d.res_hora.slice(0, 5) <= DF.ahora().hora) errores.res_hora = 'Esa hora ya pasó.';
    if (!d.res_num_personas) errores.res_num_personas = 'Indica cuántas personas.';
    if (!['TEL', 'LOC'].includes(d.res_origen)) errores.res_origen = 'Elige si llegó por teléfono o en el local.';
    const k = Object.keys(errores);
    if (k.length) falla(errores[k[0]], k[0], errores);
    let tel = d.res_telefono.replace(/[\s()-]/g, '');
    if (/^\+593/.test(tel)) tel = '0' + tel.slice(4);
    if (bd.reservas.some((r) => r.res_telefono === tel && r.res_fecha === d.res_fecha && ['PEN', 'CNF'].includes(r.estado_res))) {
      falla('Ese teléfono ya tiene una reserva activa para ese día.', 'res_telefono');
    }
    const r = insertar('reservas', { ...d, res_telefono: tel, res_hora: d.res_hora.length === 5 ? d.res_hora + ':00' : d.res_hora, estado_res: 'PEN' });
    return { id: r.id_reserva, mensaje: `Reserva ${r.id_reserva} registrada.` };
  },
  reserva_confirmar(p, usr) {
    const r = exigeDoc('reservas', p.id_reserva, 'estado_res', ['PEN'], 'confirmar');
    actualizar('reservas', r, { estado_res: 'CNF', id_empleado: bd.usuarios.find((u) => u.id_usuario === usr).id_empleado });
    return { mensaje: 'Reserva confirmada.' };
  },
  reserva_cancelar(p) {
    const r = exigeDoc('reservas', p.id_reserva, 'estado_res', ['PEN', 'CNF'], 'cancelar');
    if (!p.motivo || String(p.motivo).length < 3) falla('Indica el motivo de la cancelación.', 'motivo', { motivo: 'Indica el motivo.' });
    actualizar('reservas', r, { estado_res: 'CAN', res_motivo_cancelacion: String(p.motivo).slice(0, 150) });
    return { mensaje: 'Reserva cancelada.' };
  },
  reserva_asistio(p) {
    const r = exigeDoc('reservas', p.id_reserva, 'estado_res', ['PEN', 'CNF'], 'registrar asistencia');
    actualizar('reservas', r, { estado_res: 'ASI' });
    return { mensaje: 'Asistencia registrada.' };
  },
  reserva_no_asistio(p) {
    const r = exigeDoc('reservas', p.id_reserva, 'estado_res', ['PEN', 'CNF'], 'registrar inasistencia');
    actualizar('reservas', r, { estado_res: 'NAS' });
    return { mensaje: 'Se registró que el cliente no asistió.' };
  },
  /* ---------------- TALENTO HUMANO ---------------- */
  pago_generar_nomina(p) {
    const pg = exigeDoc('pagos', p.id_pago, 'estado_pag', ['ABI'], 'generar la nómina');
    const iess = param('DESCUENTO_IESS');
    let n = 0;
    for (const e of bd.empleados.filter((x) => x.estado_emp === 'ACT')) {
      if (buscar('pagxemp', { id_pago: pg.id_pago, id_empleado: e.id_empleado })) continue;
      insertar('pagxemp', { id_pago: pg.id_pago, id_empleado: e.id_empleado, pxe_sueldo: e.emp_sueldo, estado_pxe: 'ABI' });
      if (Number(e.emp_sueldo) > 0 && iess) insertar('desxempxpag', { id_pago: pg.id_pago, id_empleado: e.id_empleado, id_descuento: iess, dxe_fecha: pg.pag_fecha_fin, dxe_valor: redondear(e.emp_sueldo * 0.0945), estado_dxe: 'ABI' });
      recalcularNomina(pg.id_pago, e.id_empleado);
      n++;
    }
    return { mensaje: n ? `Nómina generada: ${n} empleado(s) incluidos.` : 'Todos los empleados activos ya estaban en la nómina.' };
  },
  pago_agregar_bonificacion(p) {
    const pg = exigeDoc('pagos', p.id_pago, 'estado_pag', ['ABI'], 'agregar bonificaciones');
    return agregarNomina(pg, p, 'bonxempxpag', 'bonificaciones', 'id_bonificacion', 'bxe', 'bon_valor', 'Bonificación agregada.');
  },
  pago_agregar_descuento(p) {
    const pg = exigeDoc('pagos', p.id_pago, 'estado_pag', ['ABI'], 'agregar descuentos');
    return agregarNomina(pg, p, 'desxempxpag', 'descuentos', 'id_descuento', 'dxe', 'des_valor', 'Descuento agregado.');
  },
  pago_aprobar(p) {
    const pg = exigeDoc('pagos', p.id_pago, 'estado_pag', ['ABI'], 'aprobar');
    const filas = bd.pagxemp.filter((x) => x.id_pago === pg.id_pago);
    if (!filas.length) falla('Genera la nómina antes de aprobar el rol de pagos.');
    filas.forEach((x) => actualizar('pagxemp', x, { estado_pxe: 'APR' }));
    bd.bonxempxpag.filter((x) => x.id_pago === pg.id_pago).forEach((x) => actualizar('bonxempxpag', x, { estado_bxe: 'APR' }));
    bd.desxempxpag.filter((x) => x.id_pago === pg.id_pago).forEach((x) => actualizar('desxempxpag', x, { estado_dxe: 'APR' }));
    actualizar('pagos', pg, { estado_pag: 'APR' });
    const bruto = filas.reduce((s, x) => s + Number(x.pxe_sueldo) + Number(x.pxe_bonificaciones), 0);
    const desc = filas.reduce((s, x) => s + Number(x.pxe_descuentos), 0);
    asientoAutomatico('Nómina ' + pg.id_pago, 'NOM', pg.id_pago, [['CTA_GASTO_SUELDOS', bruto, 0], ['CTA_IESS_POR_PAGAR', 0, desc], ['CTA_BANCOS', 0, bruto - desc]]);
    return { mensaje: 'Rol de pagos aprobado y contabilizado.' };
  },
  pago_anular(p) {
    const pg = exigeDoc('pagos', p.id_pago, 'estado_pag', ['ABI'], 'anular');
    bd.pagxemp.filter((x) => x.id_pago === pg.id_pago).forEach((x) => actualizar('pagxemp', x, { estado_pxe: 'ANU' }));
    actualizar('pagos', pg, { estado_pag: 'ANU' });
    return { mensaje: 'Rol de pagos anulado.' };
  },
  /* ---------------- CONTABILIDAD ---------------- */
  asiento_agregar_linea(p) {
    exigeDoc('asientos', p.id_asiento, 'estado_asi', ['ABI', 'PEN', 'ERR'], 'agregar líneas');
    const d = validarParametros('ctaxasi', { ...p, cxa_debe: p.cxa_debe ?? 0, cxa_haber: p.cxa_haber ?? 0 }, ['id_cuenta', 'id_centrocosto', 'cxa_debe', 'cxa_haber']);
    if (!d.id_cuenta) falla('Elige la cuenta.', 'id_cuenta', { id_cuenta: 'Elige la cuenta.' });
    if (!buscar('cuentas', { id_cuenta: d.id_cuenta }).cue_es_detalle) falla('Solo las cuentas de detalle reciben movimientos.', 'id_cuenta');
    if ((d.cxa_debe > 0) === (d.cxa_haber > 0)) falla('Ingresa un valor en el Debe o en el Haber (solo uno).', 'cxa_debe', { cxa_debe: 'Debe o Haber, solo uno.' });
    const n = Math.max(0, ...bd.ctaxasi.filter((x) => x.id_asiento === p.id_asiento).map((x) => x.cxa_linea)) + 1;
    insertar('ctaxasi', { id_asiento: p.id_asiento, cxa_linea: n, ...d, estado_cxa: 'ABI' });
    recalcularAsiento(p.id_asiento);
    return { mensaje: 'Línea agregada al asiento.' };
  },
  asiento_aprobar(p) {
    const a = exigeDoc('asientos', p.id_asiento, 'estado_asi', ['ABI', 'PEN', 'ERR'], 'aprobar');
    recalcularAsiento(a.id_asiento);
    if (a.asi_total_debe === a.asi_total_haber && a.asi_total_debe > 0) {
      actualizar('asientos', a, { estado_asi: 'APR' });
      bd.ctaxasi.filter((x) => x.id_asiento === a.id_asiento).forEach((x) => actualizar('ctaxasi', x, { estado_cxa: 'APR' }));
      return { mensaje: 'Asiento aprobado y mayorizado.', ok: true };
    }
    actualizar('asientos', a, { estado_asi: 'ERR' });
    return { mensaje: `El asiento no cuadra (Debe ${DF.moneda(a.asi_total_debe)} / Haber ${DF.moneda(a.asi_total_haber)}): quedó en estado Error.`, ok: false };
  },
  asiento_reabrir(p) {
    const a = exigeDoc('asientos', p.id_asiento, 'estado_asi', ['ERR'], 'reabrir');
    actualizar('asientos', a, { estado_asi: 'ABI' });
    return { mensaje: 'Asiento reabierto.' };
  },
  asiento_anular(p) {
    const a = exigeDoc('asientos', p.id_asiento, 'estado_asi', ['ABI', 'PEN', 'ERR'], 'anular');
    actualizar('asientos', a, { estado_asi: 'ANU' });
    return { mensaje: 'Asiento anulado.' };
  },
  /* ---------------- SEGURIDAD ---------------- */
  usuario_crear(p) {
    const errores = {};
    const nombre = String(p.usr_username || '').toLowerCase();
    if (!/^[a-z0-9._-]{3,30}$/.test(nombre)) errores.usr_username = 'De 3 a 30 caracteres: minúsculas, números, punto o guion.';
    else if (bd.usuarios.some((u) => u.usr_username === nombre)) errores.usr_username = 'Ese nombre de usuario ya existe.';
    if (!p.id_empleado) errores.id_empleado = 'Elige el empleado.';
    else if (bd.usuarios.some((u) => u.id_empleado === p.id_empleado)) errores.id_empleado = 'Ese empleado ya tiene un usuario.';
    const ec = DF.validarClave(p.clave);
    if (ec) errores.clave = ec;
    if (!Array.isArray(p.roles) || !p.roles.length) errores.roles = 'Elige al menos un rol.';
    const k = Object.keys(errores);
    if (k.length) falla(errores[k[0]], k[0], errores);
    const u = insertar('usuarios', { id_empleado: p.id_empleado, usr_username: nombre, usr_requierecambioclave: true, usr_fechacambioclave: ahoraISO() });
    bd._claves[u.id_usuario] = p.clave;
    for (const r of p.roles) {
      const rol = buscar('roles', { id_rol: r });
      if (!rol || rol.estado_rol !== 'ACT') falla('Uno de los roles no existe o está inactivo.', 'roles');
      insertar('usuariosxroles', { id_usuario: u.id_usuario, id_rol: r, estado_uxr: 'ACT' });
    }
    return { id: u.id_usuario, mensaje: `Usuario "${nombre}" creado. Deberá cambiar la clave en su primer ingreso.` };
  },
  usuario_restablecer_clave(p) {
    const u = buscar('usuarios', { id_usuario: p.id_usuario });
    if (!u) falla('El usuario no existe.');
    const ec = DF.validarClave(p.clave);
    if (ec) falla(ec, 'clave', { clave: ec });
    bd._claves[u.id_usuario] = p.clave;
    actualizar('usuarios', u, { usr_requierecambioclave: true, usr_intentosfallidos: 0, usr_fechacambioclave: ahoraISO(), estado_usr: u.estado_usr === 'BLO' ? 'ACT' : u.estado_usr });
    cerrarSesionesDe(u.id_usuario);
    return { mensaje: 'Clave restablecida. El usuario deberá cambiarla al ingresar.' };
  },
  usuario_desbloquear(p) {
    const u = buscar('usuarios', { id_usuario: p.id_usuario });
    if (!u || u.estado_usr !== 'BLO') falla('El usuario no está bloqueado.');
    actualizar('usuarios', u, { estado_usr: 'ACT', usr_intentosfallidos: 0 });
    return { mensaje: 'Usuario desbloqueado.' };
  },
  usuario_cerrar_sesiones(p) {
    const u = buscar('usuarios', { id_usuario: p.id_usuario });
    if (!u) falla('El usuario no existe.');
    cerrarSesionesDe(u.id_usuario);
    return { mensaje: 'Se cerraron las sesiones del usuario.' };
  },
};

function cambiarComanda(id, estado, desde, mensaje) {
  const c = exigeDoc('comandas', id, 'estado_com', desde, 'cambiar la comanda');
  bd.proxcom.filter((l) => l.id_comanda === id && ['PEN', 'PRE'].includes(l.estado_pxc))
    .forEach((l) => actualizar('proxcom', l, { estado_pxc: estado, pxc_qty_entregada: estado === 'ENT' ? l.pxc_cantidad : l.pxc_qty_entregada }));
  actualizar('comandas', c, { estado_com: estado, com_fecha_despacho: estado === 'ENT' ? ahoraISO() : c.com_fecha_despacho });
  // Cancelada con la cuenta aún abierta: sus productos salen de la cuenta.
  const f = buscar('facturas', { id_factura: c.id_factura });
  if (estado === 'CAN' && f && f.estado_fac === 'ABI') {
    const lineas = bd.proxcom.filter((l) => l.id_comanda === id).map((l) => l.pxf_linea);
    bd.proxfac.filter((l) => l.id_factura === f.id_factura && lineas.includes(l.pxf_linea)).forEach((l) => actualizar('proxfac', l, { estado_pxf: 'ANU' }));
    recalcularFactura(f.id_factura);
    if (Number(f.fac_descuento) >= Number(f.fac_subtotal)) { actualizar('facturas', f, { fac_descuento: 0 }); recalcularFactura(f.id_factura); }
    return { mensaje: mensaje + ' Sus productos salieron de la cuenta.' };
  }
  return { mensaje };
}

function agregarNomina(pg, p, tabla, catalogo, colCat, pre, colValor, mensaje) {
  const d = validarParametros(tabla, p, ['id_empleado', colCat, pre + '_valor'], ['id_empleado', colCat, pre + '_valor']);
  const errores = {};
  if (!d.id_empleado) errores.id_empleado = 'Elige el empleado.';
  if (!d[colCat]) errores[colCat] = 'Elige una opción.';
  const k = Object.keys(errores);
  if (k.length) falla(errores[k[0]], k[0], errores);
  if (!buscar('pagxemp', { id_pago: pg.id_pago, id_empleado: d.id_empleado })) falla('Ese empleado no está en esta nómina. Genera la nómina primero.', 'id_empleado');
  const valor = d[pre + '_valor'] ?? Number(buscar(catalogo, { [colCat]: d[colCat] })[colValor]);
  if (!(valor > 0)) falla('El valor debe ser mayor a cero.', pre + '_valor');
  if (buscar(tabla, { id_pago: pg.id_pago, id_empleado: d.id_empleado, [colCat]: d[colCat], [pre + '_fecha']: hoy() })) falla('Ya se registró hoy para este empleado.', colCat);
  insertar(tabla, { id_pago: pg.id_pago, id_empleado: d.id_empleado, [colCat]: d[colCat], [pre + '_fecha']: hoy(), [pre + '_valor']: valor, ['estado_' + pre]: 'ABI' });
  recalcularNomina(pg.id_pago, d.id_empleado);
  return { mensaje };
}

export default DF.api;
