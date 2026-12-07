/* =========================================================================
   REPOSITORIO DEL TABLERO (Repository + Singleton)
   Indicadores del día para la pantalla de inicio del ERP. Cada bloque se
   calcula solo si el usuario tiene permiso de ver ese módulo.
   "Hoy" es la fecha de Ecuador según la base (fn_hoy()).
   ========================================================================= */
'use strict';

const Database = require('../models/database');

let instancia = null;

const num = (v) => (v === null || v === undefined ? 0 : Number(v));

class TableroRepository {
  constructor() {
    if (instancia) return instancia;
    this.db = Database.obtener();
    instancia = this;
  }

  static obtener() {
    return instancia || new TableroRepository();
  }

  /** @param {(modulo: string, accion?: string) => Promise<boolean>} puede */
  async indicadores(puede) {
    const q = (sql) => this.db.prisma.$queryRawUnsafe(sql);
    const v = {};
    const [reservas, ventas, comandas, inventario, compras, recepciones, contabilidad, auditar] = await Promise.all([
      puede('RESERVAS'), puede('VENTAS'), puede('COMANDAS'), puede('INVENTARIO'), puede('COMPRAS'),
      puede('RECEPCIONES'), puede('CONTABILIDAD'), puede('SEGURIDAD', 'AUDITAR'),
    ]);

    if (reservas) {
      const [r] = await q(`select count(*) filter (where res_fecha = fn_hoy() and estado_res in ('PEN','CNF')) as hoy,
                                  count(*) filter (where res_fecha >= fn_hoy() and estado_res = 'PEN') as pendientes
                             from reservas`);
      v.reservas_hoy = num(r.hoy);
      v.reservas_pendientes = num(r.pendientes);
      v.proximas_reservas = (await q(`select id_reserva, res_nombre_contacto, to_char(res_fecha, 'YYYY-MM-DD') as res_fecha,
                                             to_char(res_hora, 'HH24:MI') as res_hora, res_num_personas, estado_res
                                        from reservas where res_fecha >= fn_hoy() and estado_res in ('PEN','CNF')
                                       order by res_fecha, res_hora limit 6`))
        .map((x) => ({ ...x, id_reserva: x.id_reserva.trim(), estado_res: x.estado_res.trim() }));
    }
    if (ventas) {
      const [r] = await q(`select coalesce(sum(fac_total) filter (where estado_fac = 'APR'
                                    and (fac_fecha at time zone 'America/Guayaquil')::date = fn_hoy()), 0) as ventas,
                                  count(*) filter (where estado_fac = 'ABI') as abiertas
                             from facturas`);
      v.ventas_hoy = num(r.ventas);
      v.facturas_abiertas = num(r.abiertas);
    }
    if (comandas) {
      const [r] = await q(`select count(*) as n from comandas where estado_com in ('PEN','PRE')`);
      v.comandas_pendientes = num(r.n);
    }
    if (inventario) {
      const [r] = await q(`select (select count(*) from insumos where estado_ins = 'ACT' and ins_stock_actual < ins_stock_minimo) as bajo,
                                  (select count(*) from lotes_insumos where estado_lot = 'ACT' and lot_qty_disponible > 0
                                      and lot_fecha_caducidad between fn_hoy() and fn_hoy() + 3) as caducan`);
      v.insumos_bajo_minimo = num(r.bajo);
      v.lotes_por_caducar = num(r.caducan);
    }
    if (compras) v.compras_abiertas = num((await q(`select count(*) as n from compras where estado_oc = 'ABI'`))[0].n);
    if (recepciones) v.recepciones_pendientes = num((await q(`select count(*) as n from recepciones where estado_rec = 'PEN'`))[0].n);
    if (contabilidad) v.asientos_error = num((await q(`select count(*) as n from asientos where estado_asi = 'ERR'`))[0].n);
    if (auditar) {
      v.usuarios_bloqueados = num((await q(`select count(*) as n from usuarios where estado_usr = 'BLO'`))[0].n);
      v.ultimos_eventos = (await q(`select l.id_log, l.id_usuario, l.log_fechahora, l.log_tablaafectada, l.log_accion, u.usr_username
                                      from log_auditoria l left join usuarios u on u.id_usuario = l.id_usuario
                                     order by l.log_fechahora desc limit 8`))
        .map((x) => ({ ...x, id_log: x.id_log.trim(), id_usuario: x.id_usuario ? x.id_usuario.trim() : null, log_fechahora: x.log_fechahora.toISOString() }));
    }
    return v;
  }
}

module.exports = TableroRepository;
