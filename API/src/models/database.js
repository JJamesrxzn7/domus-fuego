/* =========================================================================
   CONEXIÓN A POSTGRESQL · PATRÓN SINGLETON
   -------------------------------------------------------------------------
   La clase Database guarda una ÚNICA instancia de PrismaClient (el ORM) y,
   con ella, un único pool de conexiones de `pg` (driver adapter de Prisma).
   - El constructor es "privado": si alguien intenta `new Database()` por
     segunda vez, recibe la misma instancia (no se crea otro pool).
   - Todo el código pide la conexión con `Database.obtener()`.
   Así no existen varios pools compitiendo por las conexiones limitadas de
   Supabase, y al apagar el servidor se cierra un solo pool.
   ========================================================================= */
'use strict';

const fs = require('node:fs');
const { PrismaClient } = require('@prisma/client');
const { PrismaPg } = require('@prisma/adapter-pg');
const config = require('../config');

let instancia = null;

class Database {
  constructor() {
    if (instancia) return instancia; // Singleton: siempre la misma instancia

    const adaptador = new PrismaPg({
      connectionString: config.db.url,
      max: config.db.maxConexiones,
      idleTimeoutMillis: 30_000,
      connectionTimeoutMillis: 10_000,
      ssl: Database.opcionesSSL(),
    });

    /** @type {PrismaClient} Cliente del ORM (uno solo para toda la app). */
    this.prisma = new PrismaClient({
      adapter: adaptador,
      log: config.produccion ? ['error'] : ['warn', 'error'],
    });

    instancia = this;
    Object.freeze(this);
  }

  /** Punto de acceso global a la instancia única. */
  static obtener() {
    return instancia || new Database();
  }

  /**
   * SSL hacia Supabase. Con DB_SSL_CA (el certificado raíz de Supabase, pegado
   * tal cual "-----BEGIN CERTIFICATE-----…" o la ruta a su archivo .crt) además
   * se VERIFICA que el servidor sea Supabase: sin eso el tráfico va cifrado,
   * pero alguien en medio podría hacerse pasar por la base.
   */
  static opcionesSSL() {
    if (!config.db.ssl) return false;
    const ca = config.db.certificadoCA;
    if (ca) {
      const pem = ca.includes('BEGIN CERTIFICATE') ? ca.replace(/\\n/g, '\n') : fs.readFileSync(ca, 'utf8');
      return { ca: pem, rejectUnauthorized: true };
    }
    if (config.produccion) {
      console.warn('[seguridad] DB_SSL_CA no está configurado: la conexión a la base va cifrada, pero sin verificar el certificado del servidor.');
    }
    return { rejectUnauthorized: false };
  }

  /**
   * Ejecuta `trabajo` dentro de UNA transacción y antes fija quién hace el
   * cambio (app.id_usuario) y desde qué IP (app.ip). Los triggers de
   * auditoría de la base leen esos valores para la bitácora log_auditoria.
   */
  async transaccion(contexto, trabajo) {
    return this.prisma.$transaction(
      async (tx) => {
        await tx.$executeRaw`select set_config('app.id_usuario', ${contexto?.usuario || ''}, true),
                                    set_config('app.ip', ${contexto?.ip || ''}, true)`;
        return trabajo(tx);
      },
      { maxWait: 10_000, timeout: 20_000 },
    );
  }

  /** Comprueba que la base responde (lo usa /api/salud). */
  async probar() {
    const [fila] = await this.prisma.$queryRaw`select now() as ahora`;
    return fila.ahora;
  }

  async cerrar() {
    await this.prisma.$disconnect();
  }
}

module.exports = Database;
