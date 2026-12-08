/* =========================================================================
   MODELO (interfaz de datos de una tabla)
   -------------------------------------------------------------------------
   El ORM (Prisma) conoce la estructura física de las 53 tablas en
   prisma/schema.prisma. Cada archivo models/<tabla>.model.js crea una
   instancia de esta clase con las reglas de NEGOCIO de esa tabla:
     - columnas con tipo, largo, obligatorias, valores permitidos (CHECK)
     - columnas de solo lectura (las calcula la base) y ocultas (hashes)
     - qué operaciones permite (crear, editar, eliminar físico o lógico)
     - permisos (módulo + acción) y procesos (aprobar, anular…)
   Los middlewares de validación y los repositorios leen estas definiciones,
   así una regla se escribe una sola vez.
   ========================================================================= */
'use strict';

const TIPOS_TEXTO = new Set(['char', 'varchar', 'texto', 'uuid']);

class Modelo {
  /**
   * @param {object} def Definición de la tabla (ver models/*.model.js).
   */
  constructor(def) {
    this.tabla = def.tabla;                 // nombre en PostgreSQL y en Prisma
    this.ruta = def.ruta;                   // segmento de la URL: /api/<ruta>
    this.titulo = def.titulo;
    this.modulo = def.modulo;               // módulo de permisos
    // null = basta con haber iniciado sesión (catálogos que usan todos los formularios).
    this.permisoVer = def.permisoVer === undefined ? 'VER' : def.permisoVer;
    this.permisoEditar = def.permisoEditar;
    this.pk = def.pk;
    this.columnas = def.columnas;
    this.crear = Boolean(def.crear);        // POST genérico permitido
    this.editar = Boolean(def.editar);      // PUT/PATCH permitidos
    this.eliminar = def.eliminar || null;   // 'fisico' | 'logico' | null
    this.soloLectura = new Set(def.soloLectura || []);
    this.ocultas = new Set(def.ocultas || []);
    this.busqueda = def.busqueda || [];     // columnas para ?q=
    this.etiqueta = def.etiqueta || [];     // columnas que forman el nombre legible
    this.orden = def.orden || [];           // orden por defecto [[col, 'asc'|'desc']]
    this.columnaFecha = def.columnaFecha || null;
    this.condicion = def.condicion || null; // estado en que se puede editar
    this.padre = def.padre || null;         // documento padre que debe estar abierto
    this.acciones = def.acciones || {};     // procesos (aprobar, anular…)
    this.reglasTabla = def.reglasTabla || [];
    // Filtros con nombre que no son una columna: ?vencidos=true → condición Prisma calculada al consultar.
    this.filtrosEspeciales = def.filtrosEspeciales || {};

    this.columnaEstado = Object.keys(this.columnas).find((c) => c.startsWith('estado_')) || null;
    this.pkCompuesta = this.pk.length > 1;
    Object.freeze(this);
  }

  /** Columnas que se devuelven al cliente (sin hashes ni tokens). */
  get visibles() {
    return Object.keys(this.columnas).filter((c) => !this.ocultas.has(c));
  }

  /** Columnas que son llave foránea simple: { columna: { tabla, columna } }. */
  get foraneas() {
    return Object.fromEntries(Object.entries(this.columnas).filter(([, c]) => c.fk).map(([n, c]) => [n, c.fk]));
  }

  /** Nombre legible de una fila: "Picaña · Platos fuertes". */
  etiquetaDe(fila) {
    return this.etiqueta
      .map((c) => Modelo.aJSON(fila[c], this.columnas[c]?.tipo))
      .filter((v) => v !== null && v !== '')
      .map(String)
      .join(' · ');
  }

  /** `select` de Prisma con las columnas visibles. */
  seleccion() {
    return Object.fromEntries(this.visibles.map((c) => [c, true]));
  }

  /** Columnas que el cliente puede enviar al crear o editar. */
  editables({ creando }) {
    return Object.entries(this.columnas)
      .filter(([nombre, c]) => {
        if (this.ocultas.has(nombre) || this.soloLectura.has(nombre)) return false;
        if (c.generado) return false;            // id automático (fn_generar_id) o auditoría
        if (!creando && c.pk) return false;      // la clave primaria no se cambia
        return true;
      })
      .map(([nombre]) => nombre);
  }

  /** Construye el `where` de Prisma a partir de los parámetros de la URL. */
  dondeId(params) {
    const valores = Object.fromEntries(this.pk.map((c) => [c, this.aBase(c, params[c])]));
    if (!this.pkCompuesta) return valores;
    // Prisma nombra la clave compuesta uniendo las columnas con "_".
    return { [this.pk.join('_')]: valores };
  }

  /** Convierte un valor JSON al tipo que espera Prisma. */
  aBase(columna, valor) {
    const c = this.columnas[columna];
    if (valor === null || valor === undefined || !c) return valor;
    switch (c.tipo) {
      case 'fecha': return new Date(`${String(valor).slice(0, 10)}T00:00:00.000Z`);
      case 'hora': return new Date(`1970-01-01T${String(valor).length === 5 ? `${valor}:00` : valor}.000Z`);
      case 'fechahora': return new Date(valor);
      case 'entero': case 'entero_corto': return Number(valor);
      case 'decimal': return String(valor);
      case 'bool': return valor === true || valor === 'true';
      default: return TIPOS_TEXTO.has(c.tipo) ? String(valor) : valor;
    }
  }

  /** Datos del cuerpo → objeto `data` de Prisma (solo columnas permitidas). */
  datos(cuerpo, { creando }) {
    const permitidas = new Set(this.editables({ creando }));
    const data = {};
    for (const [col, valor] of Object.entries(cuerpo)) {
      if (permitidas.has(col)) data[col] = this.aBase(col, valor === '' ? null : valor);
    }
    return data;
  }

  /** Fila de la base → JSON limpio (decimales como número, fechas legibles). */
  serializar(fila) {
    if (!fila) return fila;
    const salida = {};
    for (const [col, valor] of Object.entries(fila)) {
      if (this.ocultas.has(col)) continue;
      salida[col] = Modelo.aJSON(valor, this.columnas[col]?.tipo);
    }
    return salida;
  }

  static aJSON(valor, tipo) {
    if (valor === null || valor === undefined) return null;
    if (valor instanceof Date) {
      const iso = valor.toISOString();
      if (tipo === 'fecha') return iso.slice(0, 10);
      if (tipo === 'hora') return iso.slice(11, 19);
      return iso;
    }
    if (typeof valor === 'bigint') return Number(valor);
    if (typeof valor === 'object' && typeof valor.toNumber === 'function') return valor.toNumber(); // Decimal
    if (typeof valor === 'string' && tipo === 'char') return valor.trimEnd();
    return valor;
  }
}

module.exports = Modelo;
