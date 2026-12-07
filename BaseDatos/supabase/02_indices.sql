/* =========================================================================
   DOMUS FUEGO - Script 02: ÍNDICES
   Las PK y UNIQUE ya crean su propio índice. Aquí se indexan las FK,
   estados y fechas que usan los listados y reportes.
   ========================================================================= */

-- Compras
create index if not exists idx_proveedores_nombre on proveedores (prv_nombre);
create index if not exists idx_proveedores_ciudad on proveedores (id_ciudad);
create index if not exists idx_proveedores_estado on proveedores (estado_prv);
create index if not exists idx_compras_proveedor on compras (id_proveedor);
create index if not exists idx_compras_fecha on compras (oc_fecha);
create index if not exists idx_compras_estado on compras (estado_oc);
create index if not exists idx_insxoc_insumo on insxoc (id_insumo);
create index if not exists idx_recepciones_compra on recepciones (id_compra);
create index if not exists idx_recepciones_estado on recepciones (estado_rec);
create index if not exists idx_insxrec_insumo on insxrec (id_insumo);

-- Inventario
create index if not exists idx_insumos_categoria on insumos (id_categoria);
create index if not exists idx_insumos_um on insumos (id_um_base);
create index if not exists idx_insumos_estado on insumos (estado_ins);
create index if not exists idx_conversiones_insumo on conversiones_um (id_insumo);
create index if not exists idx_insxprv_insumo on insxprv (id_insumo);
-- Índice clave para FEFO: lotes activos de un insumo ordenados por caducidad
create index if not exists idx_lotes_fefo on lotes_insumos (id_insumo, lot_fecha_caducidad, lot_fecha_ingreso)
    where estado_lot = 'ACT';
create index if not exists idx_lotes_recibo on lotes_insumos (id_recibo);
create index if not exists idx_lotes_produccion on lotes_insumos (id_produccion);
create index if not exists idx_lotes_caducidad on lotes_insumos (lot_fecha_caducidad);
create index if not exists idx_ajustes_empleado on ajustes (id_empleado);
create index if not exists idx_ajustes_fecha on ajustes (aju_fechahora);
create index if not exists idx_ajustes_estado on ajustes (estado_aju);
create index if not exists idx_insxaju_lote on insxaju (id_lote, id_insumo);
create index if not exists idx_producciones_insumo on producciones (id_insumo);
create index if not exists idx_producciones_estado on producciones (estado_prd);
create index if not exists idx_recetas_sub_insumo on recetas_subreceta (id_insumo);
create index if not exists idx_movimientos_insumo_fecha on movimientos_inventario (id_insumo, mov_fechahora);
create index if not exists idx_movimientos_lote on movimientos_inventario (id_lote);
create index if not exists idx_movimientos_documento on movimientos_inventario (mov_documento);

-- Menú
create index if not exists idx_productos_categoria on productos_menu (id_categoria);
create index if not exists idx_productos_estado on productos_menu (estado_prod);
create index if not exists idx_recetas_insumo on recetas (id_insumo);
create index if not exists idx_modificadores_grupo on modificadores (id_grupo);
create index if not exists idx_productosxgrupos_grupo on productosxgrupos (id_grupo);
create index if not exists idx_mxi_insumo on modificadoresxinsumos (id_insumo);

-- Ventas
create index if not exists idx_clientes_nombre on clientes (cli_nombre);
create index if not exists idx_clientes_ciudad on clientes (id_ciudad);
create index if not exists idx_facturas_cliente on facturas (id_cliente);
create index if not exists idx_facturas_empleado on facturas (id_empleado);
create index if not exists idx_facturas_fecha on facturas (fac_fecha);
create index if not exists idx_facturas_estado on facturas (estado_fac);
create index if not exists idx_proxfac_producto on proxfac (id_producto);
create index if not exists idx_proxfacxmod_modificador on proxfacxmod (id_modificador);
create index if not exists idx_comandas_estado_area on comandas (estado_com, com_area);
create index if not exists ix_comandas_factura on comandas (id_factura);
create index if not exists idx_proxcom_linea on proxcom (id_factura, pxf_linea);
create index if not exists idx_reservas_fecha on reservas (res_fecha, res_hora);
create index if not exists idx_reservas_estado on reservas (estado_res);
create index if not exists idx_reservas_cliente on reservas (id_cliente);

-- Talento humano
create index if not exists idx_empleados_departamento on empleados (id_departamento);
create index if not exists idx_empleados_apellido on empleados (emp_apellido1);
create index if not exists idx_empleados_estado on empleados (estado_emp);
create index if not exists idx_departamentos_responsable on departamentos (id_empleado);
create index if not exists idx_cxe_empleado on cargosxempleado (id_empleado);
create index if not exists idx_cargas_empleado on cargas (id_empleado);
create index if not exists idx_pagxemp_empleado on pagxemp (id_empleado);
create index if not exists idx_bxe_bonificacion on bonxempxpag (id_bonificacion);
create index if not exists idx_dxe_descuento on desxempxpag (id_descuento);

-- Contabilidad
create index if not exists idx_centros_departamento on centros_costos (id_departamento);
create index if not exists idx_cuentas_tipo on cuentas (cue_tipo);
create index if not exists idx_asientos_fecha on asientos (asi_fechahora);
create index if not exists idx_asientos_estado on asientos (estado_asi);
create index if not exists idx_asientos_documento on asientos (asi_documento);
create index if not exists idx_ctaxasi_cuenta on ctaxasi (id_cuenta);
create index if not exists idx_ctaxasi_centro on ctaxasi (id_centrocosto);

-- Seguridad
create index if not exists idx_uxr_rol on usuariosxroles (id_rol);
create index if not exists idx_rxp_permiso on rolesxpermisos (id_permiso);
create index if not exists idx_log_fecha on log_auditoria (log_fechahora);
create index if not exists idx_log_tabla on log_auditoria (log_tablaafectada);
create index if not exists idx_log_usuario on log_auditoria (id_usuario);
