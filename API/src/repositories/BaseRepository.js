/* =========================================================================
   REPOSITORIO BASE · PATRÓN REPOSITORY (+ Singleton por repositorio)
   -------------------------------------------------------------------------
   Es la ÚNICA capa que habla con la base de datos. Los controladores
   piden "lista las facturas" o "aprueba la factura X" y no saben si eso es
   una consulta del ORM, un procedimiento almacenado o ambas cosas.
   - El CRUD genérico usa el ORM (Prisma): findMany, create, update, delete.
   - Los procesos de negocio (aprobar, anular…) llaman a los procedimientos
     sp_* de PostgreSQL con parámetros ($1, $2…), nunca concatenando texto.
   - Cada escritura corre en una transacción que fija usuario e IP para la
     auditoría (ver Database.transaccion).
   Cada tabla tiene su clase hija en repositories/<tabla>.repository.js y
   una sola instancia de ella (Singleton) obtenida con `Clase.obtener()`.
   ========================================================================= */
'use strict';

const Database = require('../models/database');
const Modelo = require('../models/Modelo');
const ErrorApi = require('../utils/ErrorApi');

const NOMBRES_ESTADO = {
  ABI: 'abierto', APR: 'aprobado', ANU: 'anulado', PEN: 'pendiente', CNF: 'confirmado',
  ERR: 'con error', REC: 'recibido', CAN: 'cancelado', ACT: 'activo', INA: 'inactivo',
};

class BaseRepository {
  /** @param {import('../models/Modelo')} modelo */
  constructor(modelo) {
    if (Object.hasOwn(this.constructor, 'instanciaUnica')) {
      return this.constructor.instanciaUnica; // Singleton: no se crean copias
    }
    this.modelo = modelo;
    this.db = Database.obtener();
    this.constructor.instanciaUnica = this;
  }

  /** Acceso a la instancia única del repositorio de esta tabla. */
  static obtener() {
    return Object.hasOwn(this, 'instanciaUnica') ? this.instanciaUnica : new this();
  }

  /** Delegado del ORM para esta tabla (prisma.facturas, prisma.clientes…). */
  orm(cliente = this.db.prisma) {
    return cliente[this.modelo.tabla];
  }

  /* ------------------------------ LECTURA ------------------------------ */

  /**
   * Lista paginada con filtros.
   * @param {object} opciones { pagina, limite, salto, filtros, q, desde, hasta, orden }
   */
  async listar({ salto, limite, filtros = {}, q, desde, hasta, orden, especiales = [] }) {
    const where = this.construirFiltro({ filtros, q, desde, hasta, especiales });
    const [filas, total] = await Promise.all([
      this.orm().findMany({
        where,
        select: this.modelo.seleccion(),
        orderBy: this.construirOrden(orden),
        skip: salto,
        take: limite,
      }),
      this.orm().count({ where }),
    ]);
    return { datos: filas.map((f) => this.modelo.serializar(f)), total };
  }

  async obtenerPorId(params, cliente) {
    const fila = await this.orm(cliente).findUnique({
      where: this.modelo.dondeId(params),
      select: this.modelo.seleccion(),
    });
    if (!fila) throw ErrorApi.noEncontrado(`No existe ${this.modelo.titulo.toLowerCase()} con ese código.`);
    return this.modelo.serializar(fila);
  }

  /**
   * Nombres legibles de las llaves foráneas de unas filas, para mostrar
   * "Picaña" en vez de "PRO0000004": { id_producto: { PRO0000004: 'Picaña' } }.
   * Una consulta por columna foránea (con IN), no una por fila.
   */
  async etiquetas(filas) {
    const modelos = require('../models'); // carga diferida: evita dependencias circulares
    const salida = {};
    await Promise.all(Object.entries(this.modelo.foraneas).map(async ([col, fk]) => {
      salida[col] = {};
      const ref = modelos[fk.tabla];
      const valores = [...new Set(filas.map((f) => f[col]).filter((v) => v !== null && v !== undefined))];
      if (!ref || !ref.etiqueta.length || !valores.length) return;
      const select = Object.fromEntries([fk.columna, ...ref.etiqueta].map((c) => [c, true]));
      const encontrados = await this.db.prisma[fk.tabla].findMany({
        where: { [fk.columna]: { in: valores.map((v) => ref.aBase(fk.columna, v)) } },
        select,
      });
      for (const r of encontrados) salida[col][String(Modelo.aJSON(r[fk.columna], ref.columnas[fk.columna].tipo))] = ref.etiquetaDe(r);
    }));
    return salida;
  }

  /**
   * Lista corta para los selectores de los formularios: [{ v, t, e }].
   * Por defecto solo registros vigentes; máximo 200, ordenados por nombre.
   */
  async opciones({ filtros = {}, q, inactivos }) {
    const m = this.modelo;
    const where = this.construirFiltro({ filtros });
    const y = where.AND ? [...where.AND] : [];
    if (m.columnaEstado && !inactivos && filtros[m.columnaEstado] === undefined) {
      y.push({ [m.columnaEstado]: { in: ['ACT', 'ABI', 'PEN', 'APR', 'CNF'] } });
    }
    const textos = m.etiqueta.filter((c) => ['char', 'varchar', 'texto'].includes(m.columnas[c].tipo));
    if (q && textos.length) y.push({ OR: textos.map((c) => ({ [c]: { contains: q, mode: 'insensitive' } })) });
    const columnas = [...new Set([m.pk[0], ...m.etiqueta, ...(m.columnaEstado ? [m.columnaEstado] : [])])];
    const filas = await this.orm().findMany({
      where: y.length ? { AND: y } : {},
      select: Object.fromEntries(columnas.map((c) => [c, true])),
      orderBy: m.etiqueta.map((c) => ({ [c]: 'asc' })),
      take: 200,
    });
    return filas.map((f) => ({
      v: String(Modelo.aJSON(f[m.pk[0]], m.columnas[m.pk[0]].tipo)),
      t: m.etiquetaDe(f),
      e: m.columnaEstado ? String(f[m.columnaEstado]).trim() : null,
    }));
  }

  construirFiltro({ filtros = {}, q, desde, hasta, especiales = [] }) {
    const m = this.modelo;
    const y = [];
    for (const nombre of especiales) y.push(m.filtrosEspeciales[nombre]());
    for (const [col, valor] of Object.entries(filtros)) {
      y.push({ [col]: Array.isArray(valor) ? { in: valor.map((v) => m.aBase(col, v)) } : m.aBase(col, valor) });
    }
    if (q && m.busqueda.length) {
      y.push({ OR: m.busqueda.map((col) => ({ [col]: { contains: q, mode: 'insensitive' } })) });
    }
    if (m.columnaFecha && (desde || hasta)) {
      const rango = {};
      if (desde) rango.gte = new Date(`${desde}T00:00:00.000Z`);
      if (hasta) rango.lt = new Date(new Date(`${hasta}T00:00:00.000Z`).getTime() + 86_400_000);
      y.push({ [m.columnaFecha]: rango });
    }
    return y.length ? { AND: y } : {};
  }

  construirOrden(orden) {
    const lista = orden && orden.length ? orden : this.modelo.orden;
    const salida = lista.map(([col, dir]) => ({ [col]: dir }));
    // Desempate estable por la clave primaria (paginación sin saltos ni repetidos).
    for (const col of this.modelo.pk) if (!lista.some(([c]) => c === col)) salida.push({ [col]: 'asc' });
    return salida;
  }

  /* ----------------------------- ESCRITURA ----------------------------- */

  async crear(cuerpo, contexto) {
    const m = this.modelo;
    return this.db.transaccion(contexto, async (tx) => {
      const fila = await this.orm(tx).create({ data: m.datos(cuerpo, { creando: true }), select: m.seleccion() });
      return m.serializar(fila);
    });
  }

  /**
   * PUT y PATCH: la diferencia (todo o parcial) la controla la validación.
   * `protegidos` son campos sensibles ya procesados por el middleware hash
   * (por ejemplo el hash bcrypt de una clave); el cliente nunca los envía directo.
   */
  async actualizar(params, cuerpo, contexto, protegidos = {}) {
    const m = this.modelo;
    return this.db.transaccion(contexto, async (tx) => {
      await this.verificarEditable(params, tx);
      const data = { ...m.datos(cuerpo, { creando: false }), ...protegidos };
      if (!Object.keys(data).length) throw ErrorApi.solicitud('No enviaste ningún campo que se pueda modificar.');
      const fila = await this.orm(tx).update({ where: m.dondeId(params), data, select: m.seleccion() });
      return m.serializar(fila);
    });
  }

  /** Eliminación física o lógica (inactivar) según la tabla. */
  async eliminar(params, contexto) {
    const m = this.modelo;
    return this.db.transaccion(contexto, async (tx) => {
      await this.verificarEditable(params, tx);
      if (m.eliminar === 'logico') {
        const fila = await this.orm(tx).update({
          where: m.dondeId(params),
          data: { [m.columnaEstado]: 'INA' },
          select: m.seleccion(),
        });
        return { modo: 'logico', registro: m.serializar(fila) };
      }
      await this.orm(tx).delete({ where: m.dondeId(params) });
      return { modo: 'fisico' };
    });
  }

  /**
   * Reglas de estado antes de modificar:
   * - condicion: el documento solo se edita en ciertos estados (ej. factura abierta).
   * - padre: una línea solo se toca si su documento padre sigue abierto.
   */
  async verificarEditable(params, tx) {
    const m = this.modelo;
    if (!m.condicion && !m.padre) return;
    const actual = await this.orm(tx).findUnique({ where: m.dondeId(params) });
    if (!actual) throw ErrorApi.noEncontrado();
    if (m.condicion && !m.condicion.valores.includes(String(actual[m.condicion.columna]).trim())) {
      throw ErrorApi.conflicto(`No se puede modificar: el registro está ${BaseRepository.nombreEstado(actual[m.condicion.columna])}.`);
    }
    if (m.padre) {
      const where = Object.fromEntries(Object.entries(m.padre.claves).map(([hija, padre]) => [padre, actual[hija]]));
      const padre = await tx[m.padre.tabla].findUnique({ where });
      if (padre && !m.padre.valores.includes(String(padre[m.padre.columna]).trim())) {
        throw ErrorApi.conflicto(`No se puede modificar: el documento ${String(Object.values(where)[0]).trim()} está ${BaseRepository.nombreEstado(padre[m.padre.columna])}.`);
      }
    }
  }

  static nombreEstado(codigo) {
    const c = String(codigo || '').trim();
    return NOMBRES_ESTADO[c] || c;
  }

  /* ------------------------- PROCESOS (sp_*) --------------------------- */

  /**
   * Ejecuta un procedimiento almacenado dentro de una transacción con
   * auditoría. `sql` usa marcadores $1, $2… y `valores` los rellena: el
   * driver los envía aparte del texto SQL (sin riesgo de inyección).
   * Devuelve el valor de la primera columna de la primera fila.
   */
  async procedimiento(sql, valores, contexto) {
    // Muchos sp_* devuelven `void`, un tipo que el ORM no sabe leer: el
    // resultado se convierte a texto (void → '', un id → 'FAC0000001').
    const consulta = sql.replace(/^select\s+([\s\S]+)$/i, 'select ($1)::text as resultado');
    return this.db.transaccion(contexto, async (tx) => {
      const [fila] = await tx.$queryRawUnsafe(consulta, ...valores);
      const valor = fila ? fila.resultado : null;
      return typeof valor === 'string' ? valor.trim() : valor;
    });
  }
}

module.exports = BaseRepository;
