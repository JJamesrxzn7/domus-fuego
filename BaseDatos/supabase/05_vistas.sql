/* =========================================================================
   DOMUS FUEGO - Script 05: VISTAS
   Todas usan security_invoker = on: respetan los permisos (RLS) de quien
   consulta (recomendación de Supabase).
   ========================================================================= */

/* =========================================================================
   COMPRAS
   ========================================================================= */
create or replace view vw_compras_proveedores with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, c.oc_fechaentrega,
    p.id_proveedor, p.prv_nombre as proveedor, p.prv_ruc_ced as ruc_ced, p.prv_telefono as telefono,
    ci.ciu_descripcion as ciudad,
    c.oc_subtotal, c.oc_iva, c.oc_total,
    c.estado_oc, fn_traducir_estado(c.estado_oc) as estado_descripcion
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
join ciudades ci on ci.id_ciudad = p.id_ciudad;

create or replace view vw_detalle_compras with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, p.id_proveedor, p.prv_nombre as proveedor,
    i.id_insumo, i.ins_descripcion as insumo,
    d.ixo_cantidad as cantidad, um.um_descripcion as unidad_compra,
    d.ixo_valor as valor_unitario, d.ixo_subtotal as subtotal_insumo,
    d.estado_ixo as estado_detalle
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
join insxoc d on d.id_compra = c.id_compra
join insumos i on i.id_insumo = d.id_insumo
join unidades_medida um on um.id_unidad_medida = d.id_um_compra;

create or replace view vw_compras_recepciones with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, c.oc_fechaentrega, p.prv_nombre as proveedor, c.oc_total,
    c.estado_oc as estado_compra,
    r.id_recibo, r.rec_descripcion as descripcion_recepcion, r.rec_fechahora as fecha_recepcion,
    r.rec_num_produc as numero_insumos_recibidos, r.estado_rec as estado_recepcion
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
left join recepciones r on r.id_compra = c.id_compra;

-- Lo que Bodega debe recibir (sin valores de compra: el bodeguero no ve precios).
create or replace view vw_insumos_recibidos with (security_invoker = on) as
select
    r.id_recibo, r.id_compra, r.rec_fechahora as fecha_recepcion, r.estado_rec,
    i.id_insumo, i.ins_descripcion as insumo, i.ins_es_perecedero as es_perecedero,
    d.id_um_compra as unidad_compra,
    d.ixr_cantidad as cantidad_solicitada, d.ixr_qty_recibida as cantidad_recibida,
    d.ixr_cantidad - d.ixr_qty_recibida as diferencia,
    d.ixr_lote_proveedor as lote_proveedor, d.ixr_fecha_caducidad as fecha_caducidad,
    d.ixr_motivo as motivo, d.estado_ixr as estado_detalle
from recepciones r
join insxrec d on d.id_recibo = r.id_recibo
join insumos i on i.id_insumo = d.id_insumo;

/* =========================================================================
   INVENTARIO
   ========================================================================= */
create or replace view vw_insumos_inventario with (security_invoker = on) as
select
    i.id_insumo, i.ins_descripcion as insumo, c.cat_nombre as categoria,
    i.id_um_base as unidad_base, um.um_descripcion as unidad_descripcion,
    i.ins_stock_actual as stock_actual, i.ins_stock_minimo as stock_minimo,
    (i.ins_stock_actual <= i.ins_stock_minimo) as bajo_minimo,
    i.ins_costo_promedio as costo_promedio,
    round(i.ins_stock_actual * i.ins_costo_promedio, 2) as valor_inventario,
    i.ins_es_perecedero as es_perecedero, i.ins_es_subreceta as es_subreceta,
    (select min(l.lot_fecha_caducidad) from lotes_insumos l
     where l.id_insumo = i.id_insumo and l.estado_lot = 'ACT') as proxima_caducidad,
    i.estado_ins as estado
from insumos i
join unidades_medida um on um.id_unidad_medida = i.id_um_base
left join categorias c on c.id_categoria = i.id_categoria;

create or replace view vw_conversiones_insumos with (security_invoker = on) as
select
    i.id_insumo, i.ins_descripcion as insumo, cv.id_um_origen as unidad_compra,
    cv.factor_conversion, cv.id_um_destino as unidad_base,
    '1 ' || trim(cv.id_um_origen) || ' = ' || cv.factor_conversion::numeric(12,2) || ' ' || trim(cv.id_um_destino) as equivalencia
from conversiones_um cv
join insumos i on i.id_insumo = cv.id_insumo;

-- Lotes activos ordenados por FEFO, con días para vencer.
create or replace view vw_lotes_fefo with (security_invoker = on) as
select
    l.id_lote, i.id_insumo, i.ins_descripcion as insumo, l.lot_origen, l.id_recibo, l.id_produccion,
    l.lot_codigo_proveedor, l.lot_fecha_ingreso, l.lot_fecha_caducidad,
    (l.lot_fecha_caducidad - fn_hoy()) as dias_para_vencer,
    case when l.lot_fecha_caducidad is null then 'SIN CADUCIDAD'
         when l.lot_fecha_caducidad < fn_hoy() then 'VENCIDO'
         when l.lot_fecha_caducidad <= fn_hoy() + 3 then 'POR VENCER'
         else 'VIGENTE' end as alerta,
    l.lot_qty_inicial, l.lot_qty_disponible, i.id_um_base as unidad,
    l.lot_costo_unitario, round(l.lot_qty_disponible * l.lot_costo_unitario, 2) as valor,
    l.estado_lot
from lotes_insumos l
join insumos i on i.id_insumo = l.id_insumo
where l.estado_lot = 'ACT'
order by i.ins_descripcion, l.lot_fecha_caducidad nulls last, l.lot_fecha_ingreso;

-- Kárdex de inventario.
create or replace view vw_kardex with (security_invoker = on) as
select
    m.id_movimiento, m.mov_fechahora, i.id_insumo, i.ins_descripcion as insumo, m.id_lote,
    m.mov_tipo,
    case m.mov_tipo when 'INI' then 'Inventario inicial' when 'REC' then 'Recepción de compra'
                    when 'VEN' then 'Venta' when 'AJU' then 'Ajuste'
                    when 'PRC' then 'Consumo en producción' when 'PRP' then 'Producción de sub-receta' end as tipo_descripcion,
    m.mov_documento, m.mov_cantidad, i.id_um_base as unidad, m.mov_costo_unitario,
    round(m.mov_cantidad * m.mov_costo_unitario, 2) as valor,
    m.user_id
from movimientos_inventario m
join insumos i on i.id_insumo = m.id_insumo;

create or replace view vw_ajustes_inventario with (security_invoker = on) as
select
    a.id_ajuste, a.aju_fechahora as fecha_ajuste, a.aju_descripcion as descripcion_ajuste,
    a.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.id_lote, i.id_insumo, i.ins_descripcion as insumo,
    d.ixa_cantidad as cantidad_ajuste, d.ixa_qty_ajustada as saldo_lote_ajustado,
    d.ixa_tipo_motivo as motivo, d.ixa_observacion as observacion,
    round(d.ixa_cantidad * l.lot_costo_unitario, 2) as valor,
    a.estado_aju as estado_ajuste, d.estado_ixa as estado_detalle
from ajustes a
join insxaju d on d.id_ajuste = a.id_ajuste
join insumos i on i.id_insumo = d.id_insumo
join lotes_insumos l on l.id_lote = d.id_lote
join empleados e on e.id_empleado = a.id_empleado;

create or replace view vw_producciones with (security_invoker = on) as
select
    p.id_produccion, p.prd_fechahora, i.id_insumo, i.ins_descripcion as subreceta,
    p.prd_cantidad, i.id_um_base as unidad, p.prd_costo_total,
    case when p.prd_cantidad > 0 then round(p.prd_costo_total / p.prd_cantidad, 4) end as costo_unitario,
    p.prd_fecha_caducidad, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    p.estado_prd
from producciones p
join insumos i on i.id_insumo = p.id_insumo
join empleados e on e.id_empleado = p.id_empleado;

/* =========================================================================
   MENÚ, RECETAS Y COSTEO
   ========================================================================= */
create or replace view vw_recetas_detalle with (security_invoker = on) as
select
    p.id_producto, p.pro_descripcion as producto, c.cat_nombre as categoria,
    i.id_insumo, i.ins_descripcion as insumo,
    r.rec_cantidad as cantidad, i.id_um_base as unidad, r.rec_porcentaje_merma as merma_pct,
    round(r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100), 2) as cantidad_bruta,
    i.ins_costo_promedio as costo_unitario,
    round(r.rec_cantidad * (1 + r.rec_porcentaje_merma / 100) * i.ins_costo_promedio, 4) as costo_linea,
    r.rec_instrucciones as instrucciones
from recetas r
join productos_menu p on p.id_producto = r.id_producto
join categorias c on c.id_categoria = p.id_categoria
join insumos i on i.id_insumo = r.id_insumo;

-- Food cost real vs objetivo y precio sugerido por plato.
create or replace view vw_costeo_menu with (security_invoker = on) as
select
    p.id_producto, c.cat_nombre as categoria, p.pro_descripcion as producto,
    p.pro_costo_receta as costo_receta, p.pro_precio_venta as precio_venta,
    fn_calcular_food_cost(p.pro_costo_receta, p.pro_precio_venta) as food_cost_real_pct,
    round(c.cat_food_cost_objetivo * 100, 2) as food_cost_objetivo_pct,
    case when c.cat_food_cost_objetivo is not null
         then round(p.pro_costo_receta / c.cat_food_cost_objetivo, 2) end as precio_sugerido,
    p.pro_precio_venta - p.pro_costo_receta as margen_contribucion,
    exists (select 1 from recetas r where r.id_producto = p.id_producto) as tiene_receta,
    fn_disponibilidad_producto(p.id_producto) as porciones_disponibles,
    p.estado_prod
from productos_menu p
join categorias c on c.id_categoria = p.id_categoria;

create or replace view vw_productos_sin_receta with (security_invoker = on) as
select p.id_producto, c.cat_nombre as categoria, p.pro_descripcion as producto, p.pro_precio_venta
from productos_menu p
join categorias c on c.id_categoria = p.id_categoria
where p.estado_prod = 'ACT'
  and not exists (select 1 from recetas r where r.id_producto = p.id_producto);

create or replace view vw_menu_modificadores with (security_invoker = on) as
select
    p.id_producto, p.pro_descripcion as producto,
    g.id_grupo, g.gmo_nombre as grupo, g.gmo_min_seleccion as minimo, g.gmo_max_seleccion as maximo,
    m.id_modificador, m.mod_nombre as modificador, m.mod_precio_extra as precio_extra,
    pg.pxg_orden, m.mod_orden
from productosxgrupos pg
join productos_menu p on p.id_producto = pg.id_producto
join grupos_modificadores g on g.id_grupo = pg.id_grupo and g.estado_gmo = 'ACT'
join modificadores m on m.id_grupo = g.id_grupo and m.estado_mod = 'ACT';

/* =========================================================================
   VENTAS, COMANDAS Y RESERVAS
   ========================================================================= */
create or replace view vw_facturas_clientes with (security_invoker = on) as
select
    f.id_factura, f.fac_fecha, c.id_cliente, c.cli_nombre as cliente, c.cli_ruc_ced as ruc_ced,
    c.cli_telefono as telefono, ci.ciu_descripcion as ciudad,
    f.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as atendido_por,
    f.fac_descripcion as descripcion, f.fac_formapago as forma_pago,
    f.fac_subtotal, f.fac_descuento, f.fac_iva, f.fac_total, f.fac_costo_total,
    f.estado_fac as estado, fn_traducir_estado(f.estado_fac) as estado_descripcion
from facturas f
join clientes c on c.id_cliente = f.id_cliente
join ciudades ci on ci.id_ciudad = c.id_ciudad
join empleados e on e.id_empleado = f.id_empleado;

create or replace view vw_detalle_ventas with (security_invoker = on) as
select
    f.id_factura, f.fac_fecha as fecha_factura, c.id_cliente, c.cli_nombre as cliente,
    d.pxf_linea as linea, p.id_producto, p.pro_descripcion as producto,
    (select string_agg(m.mod_nombre, ', ' order by m.mod_nombre)
     from proxfacxmod x join modificadores m on m.id_modificador = x.id_modificador
     where x.id_factura = d.id_factura and x.pxf_linea = d.pxf_linea) as modificadores,
    d.pxf_observacion as observacion,
    d.pxf_cantidad as cantidad, d.pxf_precio as precio_unitario, d.pxf_subtotal as subtotal,
    d.pxf_costo as costo, d.estado_pxf as estado_detalle
from facturas f
join clientes c on c.id_cliente = f.id_cliente
join proxfac d on d.id_factura = f.id_factura
join productos_menu p on p.id_producto = d.id_producto;

-- Pantalla de cocina / barra: comandas abiertas con sus platos y modificadores.
create or replace view vw_comandas_pendientes with (security_invoker = on) as
select
    co.id_comanda, co.com_area as area, co.id_factura, co.com_fechahora,
    round(extract(epoch from (now() - co.com_fechahora)) / 60)::int as minutos_espera,
    pc.pxf_linea as linea, p.pro_descripcion as producto, pc.pxc_cantidad as cantidad,
    (select string_agg(m.mod_nombre, ', ' order by m.mod_nombre)
     from proxfacxmod x join modificadores m on m.id_modificador = x.id_modificador
     where x.id_factura = pc.id_factura and x.pxf_linea = pc.pxf_linea) as modificadores,
    pc.pxc_motivo as observacion,
    co.estado_com as estado_comanda, pc.estado_pxc as estado_linea
from comandas co
join proxcom pc on pc.id_comanda = co.id_comanda
join productos_menu p on p.id_producto = pc.id_producto
where co.estado_com in ('PEN', 'PRE');

create or replace view vw_reservas_agenda with (security_invoker = on) as
select
    r.id_reserva, r.res_fecha as fecha, r.res_hora as hora, r.res_num_personas as personas,
    r.res_nombre_contacto as contacto, r.res_telefono as telefono, r.res_mail as mail,
    r.res_ocasion as ocasion, r.res_observaciones as observaciones, r.res_origen as origen,
    r.id_cliente, c.cli_nombre as cliente,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as confirmada_por,
    r.res_fecha_registro, r.estado_res as estado, fn_traducir_estado(r.estado_res) as estado_descripcion
from reservas r
left join clientes c on c.id_cliente = r.id_cliente
left join empleados e on e.id_empleado = r.id_empleado;

/* =========================================================================
   TALENTO HUMANO
   ========================================================================= */
create or replace view vw_empleados_departamentos with (security_invoker = on) as
select
    e.id_empleado, e.emp_cedula as cedula, e.emp_apellido1 as apellido1, e.emp_apellido2 as apellido2,
    e.emp_nombre1 as nombre1, e.emp_nombre2 as nombre2,
    fn_formato_nombre(e.emp_nombre1, e.emp_nombre2, e.emp_apellido1, e.emp_apellido2) as nombre_completo,
    e.emp_sexo as sexo, e.emp_fechanacimiento as fecha_nacimiento, fn_calcular_edad(e.emp_fechanacimiento) as edad,
    e.emp_sueldo as sueldo, e.emp_direccion as direccion, e.emp_telefono as telefono, e.emp_celular as celular,
    e.emp_mail as mail, d.id_departamento, d.dep_nombre as departamento,
    (d.id_empleado = e.id_empleado) as es_responsable,
    e.estado_emp as estado
from empleados e
join departamentos d on d.id_departamento = e.id_departamento;

create or replace view vw_empleados_cargos with (security_invoker = on) as
select
    e.id_empleado, e.emp_cedula as cedula,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    c.id_cargo, c.cgo_descripcion as cargo,
    ce.cxe_fecha_inicio as fecha_inicio, ce.cxe_fecha_fin as fecha_fin, ce.estado_cxe as estado
from empleados e
join cargosxempleado ce on ce.id_empleado = e.id_empleado
join cargos c on c.id_cargo = ce.id_cargo;

create or replace view vw_cargas_empleados with (security_invoker = on) as
select
    e.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    c.id_carga, c.car_cedula as cedula_carga, c.car_apellido1 as apellido1, c.car_nombre1 as nombre1,
    c.car_sexo as sexo, c.car_fechanacimiento as fecha_nacimiento, fn_calcular_edad(c.car_fechanacimiento) as edad,
    c.car_parentesco as parentesco, c.estado_car as estado
from empleados e
join cargas c on c.id_empleado = e.id_empleado;

create or replace view vw_pagos_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, p.pag_fecha_inicio as fecha_inicio, p.pag_fecha_fin as fecha_fin,
    e.id_empleado, fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    pe.pxe_sueldo as sueldo, pe.pxe_bonificaciones as bonificaciones, pe.pxe_descuentos as descuentos,
    pe.pxe_valor_neto as valor_neto, p.estado_pag as estado_rol, pe.estado_pxe as estado
from pagos p
join pagxemp pe on pe.id_pago = p.id_pago
join empleados e on e.id_empleado = pe.id_empleado;

create or replace view vw_bonificaciones_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    b.id_bonificacion, b.bon_descripcion as bonificacion, x.bxe_fecha as fecha, x.bxe_valor as valor,
    x.estado_bxe as estado
from bonxempxpag x
join pagos p on p.id_pago = x.id_pago
join empleados e on e.id_empleado = x.id_empleado
join bonificaciones b on b.id_bonificacion = x.id_bonificacion;

create or replace view vw_descuentos_empleados with (security_invoker = on) as
select
    p.id_pago, p.pag_descripcion as pago, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.id_descuento, d.des_descripcion as descuento, x.dxe_fecha as fecha, x.dxe_valor as valor,
    x.estado_dxe as estado
from desxempxpag x
join pagos p on p.id_pago = x.id_pago
join empleados e on e.id_empleado = x.id_empleado
join descuentos d on d.id_descuento = x.id_descuento;

create or replace view vw_centros_costos with (security_invoker = on) as
select
    cc.id_centrocosto, cc.cco_nombre as centro_costo, cc.cco_presupuestomensual as presupuesto,
    d.id_departamento, d.dep_nombre as departamento, cc.estado_cco as estado
from centros_costos cc
join departamentos d on d.id_departamento = cc.id_departamento;

/* =========================================================================
   CONTABILIDAD
   ========================================================================= */
create or replace view vw_plan_cuentas with (security_invoker = on) as
select
    c.id_cuenta, c.cue_descripcion as cuenta, t.id_tipo_cta, t.tip_descripcion as tipo_cuenta,
    c.cue_es_detalle as es_detalle,
    (c.cue_debe00 + c.cue_debe01 + c.cue_debe02 + c.cue_debe03 + c.cue_debe04 + c.cue_debe05 + c.cue_debe06
     + c.cue_debe07 + c.cue_debe08 + c.cue_debe09 + c.cue_debe10 + c.cue_debe11 + c.cue_debe12 + c.cue_debe13) as total_debe,
    (c.cue_haber00 + c.cue_haber01 + c.cue_haber02 + c.cue_haber03 + c.cue_haber04 + c.cue_haber05 + c.cue_haber06
     + c.cue_haber07 + c.cue_haber08 + c.cue_haber09 + c.cue_haber10 + c.cue_haber11 + c.cue_haber12 + c.cue_haber13) as total_haber,
    c.estado_cue as estado
from cuentas c
join tipo_cuenta t on t.id_tipo_cta = c.cue_tipo;

create or replace view vw_detalle_asientos with (security_invoker = on) as
select
    a.id_asiento, a.asi_fechahora as fecha_asiento, a.asi_descripcion as descripcion_asiento,
    a.asi_origen as origen, a.asi_documento as documento, a.estado_asi as estado_asiento,
    d.cxa_linea as linea, c.id_cuenta, c.cue_descripcion as cuenta, cc.cco_nombre as centro_costo,
    d.cxa_debe as debe, d.cxa_haber as haber, d.estado_cxa as estado_detalle
from asientos a
join ctaxasi d on d.id_asiento = a.id_asiento
join cuentas c on c.id_cuenta = d.id_cuenta
left join centros_costos cc on cc.id_centrocosto = d.id_centrocosto;

create or replace view vw_resumen_asientos with (security_invoker = on) as
select
    a.id_asiento, a.asi_fechahora as fecha_asiento, a.asi_descripcion as descripcion,
    a.asi_origen as origen, a.asi_documento as documento,
    a.asi_total_debe as total_debe, a.asi_total_haber as total_haber,
    (a.asi_total_debe = a.asi_total_haber) as cuadrado,
    a.user_id as usuario, a.estado_asi as estado, fn_traducir_estado(a.estado_asi) as estado_descripcion
from asientos a;

/* =========================================================================
   SEGURIDAD
   ========================================================================= */
create or replace view vw_acceso_usuarios with (security_invoker = on) as
select
    u.id_usuario, u.usr_username as usuario, u.auth_uid, e.id_empleado,
    fn_formato_nombre(e.emp_nombre1, null, e.emp_apellido1, null) as empleado,
    d.dep_nombre as departamento,
    (select string_agg(r.rol_nombre, ', ' order by r.rol_nombre)
     from usuariosxroles ur join roles r on r.id_rol = ur.id_rol
     where ur.id_usuario = u.id_usuario and ur.estado_uxr = 'ACT') as roles,
    u.usr_ultimoacceso as ultimo_acceso, u.usr_intentosfallidos as intentos_fallidos,
    u.estado_usr as estado_usuario
from usuarios u
join empleados e on e.id_empleado = u.id_empleado
join departamentos d on d.id_departamento = e.id_departamento;

create or replace view vw_matriz_permisos with (security_invoker = on) as
select
    r.id_rol, r.rol_nombre as rol, p.id_permiso, p.prm_modulo as modulo, p.prm_accion as accion,
    p.prm_descripcion as descripcion_permiso
from roles r
join rolesxpermisos rp on rp.id_rol = r.id_rol and rp.estado_rxp = 'ACT'
join permisos p on p.id_permiso = rp.id_permiso and p.estado_prm = 'ACT';

-- LEFT JOIN: también muestra acciones del sistema o de usuarios no identificados.
create or replace view vw_log_auditoria with (security_invoker = on) as
select
    l.id_log, l.log_fechahora as fecha, coalesce(u.usr_username, 'SISTEMA') as usuario_responsable,
    l.log_tablaafectada as tabla, l.log_accion as accion_realizada, l.log_ip as direccion_ip,
    l.log_valoranterior as valor_anterior, l.log_valornuevo as valor_nuevo
from log_auditoria l
left join usuarios u on u.id_usuario = l.id_usuario;
