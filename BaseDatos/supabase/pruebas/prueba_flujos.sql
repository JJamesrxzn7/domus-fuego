/* =========================================================================
   DOMUS FUEGO - PRUEBA DE FLUJOS DE NEGOCIO
   Ejecuta los flujos principales dentro de una transacción y al final hace
   ROLLBACK: no deja datos en la base. Si alguna verificación falla, se
   detiene con un error que explica qué falló.
   ========================================================================= */
begin;

do $$
declare
    v_admin    char(10) := (select id_usuario from usuarios where usr_username = 'admin');
    v_bodega   char(10) := (select id_empleado from empleados where emp_cedula = '1700000006');
    v_cajero   char(10) := (select id_empleado from empleados where emp_cedula = '1700000005');
    v_chef     char(10) := (select id_empleado from empleados where emp_cedula = '1700000002');
    v_prov     char(10) := (select id_proveedor from proveedores where prv_ruc_ced = '1790000000101');
    v_picana   char(10) := (select id_insumo from insumos where ins_descripcion = 'Picaña uruguaya');
    v_tequila  char(10) := (select id_insumo from insumos where ins_descripcion = 'Tequila blanco');
    v_guaca    char(10) := (select id_insumo from insumos where ins_descripcion = 'Guacamole');
    v_pico     char(10) := (select id_insumo from insumos where ins_descripcion = 'Pico de gallo');
    v_ensalada char(10) := (select id_insumo from insumos where ins_descripcion = 'Ensalada fresca');
    v_sirope   char(10) := (select id_insumo from insumos where ins_descripcion = 'Sirope simple');
    v_aceite   char(10) := (select id_insumo from insumos where ins_descripcion = 'Aceite vegetal');
    v_p_picana char(10) := (select id_producto from productos_menu where pro_descripcion = 'Picaña');
    v_p_marg   char(10) := (select id_producto from productos_menu where pro_descripcion = 'Margarita');
    v_p_nachos char(10) := (select id_producto from productos_menu where pro_descripcion = 'Nachos Tex-Mex');
    v_p_combo  char(10) := (select id_producto from productos_menu where pro_descripcion = '3 Pilsener de litro');
    v_fritas   char(10) := (select id_modificador from modificadores where mod_nombre = 'Fritas');
    v_asadas   char(10) := (select id_modificador from modificadores where mod_nombre = 'Asadas');
    v_medio    char(10) := (select id_modificador from modificadores where mod_nombre = 'Medio');
    v_oc       char(10);
    v_rec      char(10);
    v_fac      char(10);
    v_aju      char(10);
    v_pag      char(10);
    v_asi      char(10);
    v_lote     char(10);
    v_n        numeric;
    v_m        numeric;
    v_txt      text;
    v_ok       boolean;
begin
    perform fn_set_usuario(v_admin);

    /* ---------- 1. COMPRA: 10 KG de picaña y 6 BOT de tequila ---------- */
    v_oc := sp_compra_crear(v_prov);
    perform sp_compra_agregar_insumo(v_oc, v_picana, 10, 22.00, 'KG');
    perform sp_compra_agregar_insumo(v_oc, v_tequila, 6, 18.00, 'BOT');
    select oc_subtotal, oc_total into v_n, v_m from compras where id_compra = v_oc;
    assert v_n = 328.00 and v_m = 377.20, format('Totales OC incorrectos: %s / %s', v_n, v_m);

    perform sp_compra_aprobar(v_oc);
    select id_recibo into v_rec from recepciones where id_compra = v_oc and estado_rec = 'PEN';
    assert v_rec is not null, 'No se generó la recepción pendiente';
    assert (select count(*) from insxrec where id_recibo = v_rec) = 2, 'La recepción no copió el detalle';
    select asi_total_debe, asi_total_haber into v_n, v_m from asientos where asi_documento = v_oc and asi_origen = 'COM';
    assert v_n = 377.20 and v_m = 377.20, format('Asiento de compra incorrecto: %s / %s', v_n, v_m);

    /* ---------- 2. RECEPCIÓN con lote y caducidad -> conversión de unidades ---------- */
    -- Sin caducidad en un perecedero debe fallar
    begin
        perform sp_recepcion_registrar_linea(v_rec, v_picana, 10, 'UY-778', null);
        perform sp_recepcion_registrar_linea(v_rec, v_tequila, 6, 'TQ-01', null);
        perform sp_recepcion_recibir(v_rec);
        raise exception 'DEBIO_FALLAR';
    exception when others then
        assert sqlerrm <> 'DEBIO_FALLAR', 'Se aceptó un perecedero sin caducidad';
    end;
    perform sp_recepcion_registrar_linea(v_rec, v_picana, 10, 'UY-778', fn_hoy() + 5);  -- caduca ANTES que el lote inicial
    perform sp_recepcion_registrar_linea(v_rec, v_tequila, 5, 'TQ-01', null, 'Botella rota en transporte');
    perform sp_recepcion_recibir(v_rec);
    select lot_qty_inicial, lot_costo_unitario into v_n, v_m
    from lotes_insumos where id_recibo = v_rec and id_insumo = v_picana;
    assert v_n = 10000 and v_m = 0.022, format('Lote de picaña: %s g a %s', v_n, v_m);
    select lot_qty_inicial, lot_costo_unitario into v_n, v_m
    from lotes_insumos where id_recibo = v_rec and id_insumo = v_tequila;
    assert v_n = 3750 and v_m = 0.024, format('Lote de tequila: %s ml a %s', v_n, v_m);
    assert (select ins_stock_actual from insumos where id_insumo = v_picana) = 30000, 'Stock de picaña no sincronizado';

    /* ---------- 3. PRODUCCIÓN de sub-recetas ---------- */
    perform sp_produccion_aprobar(sp_produccion_crear(v_guaca, 2000, v_chef));
    perform sp_produccion_aprobar(sp_produccion_crear(v_pico, 2000, v_chef));
    perform sp_produccion_aprobar(sp_produccion_crear(v_ensalada, 3000, v_chef));
    perform sp_produccion_aprobar(sp_produccion_crear(v_sirope, 2000, v_chef));
    assert (select ins_stock_actual from insumos where id_insumo = v_guaca) = 2000, 'No se creó el lote de guacamole';
    assert (select ins_costo_promedio from insumos where id_insumo = v_guaca) > 0, 'El guacamole no tiene costo';
    assert (select pro_costo_receta from productos_menu where id_producto = v_p_nachos) > 0, 'Costo de receta de nachos no recalculado';

    /* ---------- 4. VENTA con modificadores y descuento FEFO ---------- */
    v_fac := sp_factura_crear(v_cajero, null, 'TARJETA', 'Prueba de venta');
    perform sp_factura_agregar_producto(v_fac, v_p_picana, 2, array[v_fritas, v_medio], 'Uno sin sal');
    perform sp_factura_agregar_producto(v_fac, v_p_picana, 1, array[v_asadas]);
    perform sp_factura_agregar_producto(v_fac, v_p_marg, 1);
    perform sp_factura_agregar_producto(v_fac, v_p_nachos, 1);
    perform sp_factura_agregar_producto(v_fac, v_p_combo, 1);

    -- Validación de modificadores: picaña sin elegir papas debe fallar
    begin
        perform sp_factura_agregar_producto(v_fac, v_p_picana, 1, '{}');
        raise exception 'DEBIO_FALLAR';
    exception when others then
        assert sqlerrm <> 'DEBIO_FALLAR', 'Se aceptó una picaña sin papas a elección';
    end;

    select fac_subtotal, fac_iva, fac_total into v_n, v_m, v_txt from facturas where id_factura = v_fac;
    -- 3 x 18 + 5 + 4 + 12 = 75.00 ; IVA 11.25 ; total 86.25
    assert v_n = 75.00 and v_m = 11.25 and v_txt::numeric = 86.25, format('Totales factura: %s %s %s', v_n, v_m, v_txt);

    perform sp_factura_aprobar(v_fac);

    -- FEFO: la picaña sale primero del lote de la recepción (caduca en 5 días)
    select l.lot_qty_disponible into v_n from lotes_insumos l where l.id_recibo = v_rec and l.id_insumo = v_picana;
    assert v_n = 10000 - 3 * 275, format('FEFO incorrecto en picaña: queda %s en el lote recibido', v_n);
    -- Aceite solo por las papas FRITAS (2 platos x 40 ml) + nachos no usan aceite
    select -sum(mov_cantidad) into v_n from movimientos_inventario where mov_documento = v_fac and id_insumo = v_aceite;
    assert v_n = 80, format('Aceite consumido incorrecto: %s', v_n);
    -- Combo 1:3 de Pilsener
    select -sum(m.mov_cantidad) into v_n from movimientos_inventario m
    join insumos i on i.id_insumo = m.id_insumo
    where m.mov_documento = v_fac and i.ins_descripcion = 'Pilsener 1L';
    assert v_n = 3, format('Combo de Pilsener descontó %s', v_n);
    -- Comandas de cocina y barra (el combo de cerveza no requiere preparación)
    assert (select count(*) from comandas where id_factura = v_fac) = 2, 'No se generaron 2 comandas';
    assert (select count(*) from proxcom pc join comandas c on c.id_comanda = pc.id_comanda
            where c.id_factura = v_fac and c.com_area = 'COC') = 3, 'La comanda de cocina debe tener 3 líneas';
    -- Asiento de venta cuadrado con costo de ventas
    select asi_total_debe, asi_total_haber into v_n, v_m from asientos where asi_documento = v_fac;
    assert v_n = v_m and v_n > 86.25, format('Asiento de venta: %s / %s', v_n, v_m);
    assert (select fac_costo_total from facturas where id_factura = v_fac) > 0, 'Sin costo de venta';

    -- Comanda: PEN -> PRE -> ENT
    perform sp_comanda_cambiar_estado((select id_comanda from comandas where id_factura = v_fac and com_area = 'COC'), 'PRE');
    perform sp_comanda_cambiar_estado((select id_comanda from comandas where id_factura = v_fac and com_area = 'COC'), 'ENT');
    assert (select estado_com from comandas where id_factura = v_fac and com_area = 'COC') = 'ENT', 'Comanda no entregada';

    -- Stock insuficiente: 200 picañas deben fallar y no dejar nada a medias
    v_fac := sp_factura_crear(v_cajero);
    perform sp_factura_agregar_producto(v_fac, v_p_picana, 200, array[v_asadas]);
    v_n := (select ins_stock_actual from insumos where id_insumo = v_picana);
    begin
        perform sp_factura_aprobar(v_fac);
        raise exception 'DEBIO_FALLAR';
    exception when others then
        assert sqlerrm like 'Stock insuficiente%', 'Mensaje inesperado: ' || sqlerrm;
    end;
    assert (select ins_stock_actual from insumos where id_insumo = v_picana) = v_n, 'Quedó stock descontado a medias';
    assert (select estado_fac from facturas where id_factura = v_fac) = 'ABI', 'La factura fallida cambió de estado';
    perform sp_factura_anular(v_fac);

    /* ---------- 5. AJUSTE por merma de porcionamiento ---------- */
    select id_lote into v_lote from lotes_insumos where id_recibo = v_rec and id_insumo = v_picana;
    v_aju := sp_ajuste_crear(v_bodega, 'Limpieza de grasa en picaña');
    perform sp_ajuste_agregar_lote(v_aju, v_lote, -500, 'MERMA_PORCIONAMIENTO');
    perform sp_ajuste_aprobar(v_aju);
    assert (select lot_qty_disponible from lotes_insumos where id_lote = v_lote) = 10000 - 825 - 500, 'Ajuste no aplicado al lote';
    select asi_total_debe into v_n from asientos where asi_documento = v_aju;
    assert v_n = 11.00, format('Asiento de merma: %s (esperado 500 g x 0.022 = 11.00)', v_n);

    /* ---------- 6. RESERVA (como la web, con la función pública) ---------- */
    v_txt := sp_reserva_crear('Ana Torres', '0987451236', fn_hoy() + 3, '20:00', 4, 'ana@ejemplo.ec', 'Cumpleaños');
    perform sp_reserva_confirmar(v_txt::char(10), v_cajero);
    perform sp_reserva_registrar_asistencia(v_txt::char(10), true);
    assert (select estado_res from reservas where id_reserva = v_txt) = 'ASI', 'Flujo de reserva incorrecto';
    begin
        perform sp_reserva_crear('Fecha pasada', '0987451237', fn_hoy() - 1, '20:00', 2);
        raise exception 'DEBIO_FALLAR';
    exception when others then
        assert sqlerrm <> 'DEBIO_FALLAR', 'Se aceptó una reserva en el pasado';
    end;

    /* ---------- 7. NÓMINA con IESS ---------- */
    v_pag := sp_pago_crear('Nómina de prueba', date_trunc('month', fn_hoy())::date, (date_trunc('month', fn_hoy()) + interval '1 month - 1 day')::date);
    perform sp_pago_generar_nomina(v_pag);
    perform sp_pago_agregar_bonificacion(v_pag, v_chef, (select id_bonificacion from bonificaciones where bon_descripcion = 'Bono por desempeño'));
    select pxe_valor_neto into v_n from pagxemp where id_pago = v_pag and id_empleado = v_chef;
    assert v_n = 1000 + 50 - 94.50, format('Neto del chef: %s', v_n);
    perform sp_pago_aprobar(v_pag);
    select asi_total_debe, asi_total_haber into v_n, v_m from asientos where asi_documento = v_pag;
    assert v_n = v_m and v_n = (select sum(emp_sueldo) + 50 from empleados where estado_emp = 'ACT'), format('Asiento de nómina: %s / %s', v_n, v_m);

    /* ---------- 8. CONTABILIDAD: partida doble y mayorización ---------- */
    v_asi := sp_asiento_crear('Asiento manual descuadrado');
    perform sp_asiento_agregar_linea(v_asi, '1.1.01.01.01', 100, 0);
    perform sp_asiento_agregar_linea(v_asi, '3.1.01.01.01', 0, 90);
    v_txt := sp_asiento_aprobar(v_asi);
    assert v_txt like 'ERR%' and (select estado_asi from asientos where id_asiento = v_asi) = 'ERR', 'No pasó a ERR: ' || v_txt;
    perform sp_asiento_reabrir(v_asi);
    perform sp_asiento_agregar_linea(v_asi, '3.1.01.01.01', 0, 10);
    v_txt := sp_asiento_aprobar(v_asi);
    assert v_txt like 'APR%', 'No se aprobó: ' || v_txt;
    -- Aprobar los asientos automáticos pendientes
    perform sp_asiento_aprobar(id_asiento) from asientos where estado_asi = 'PEN';
    select sum(total_debe) - sum(total_haber) into v_n from vw_plan_cuentas;
    assert v_n = 0, format('El mayor no cuadra: diferencia %s', v_n);

    /* ---------- 9. AUDITORÍA ---------- */
    assert (select count(*) from log_auditoria where log_accion = 'UPDATE-APROBAR' and id_usuario = v_admin) > 0,
        'La auditoría no registró aprobaciones con el usuario';

    raise notice 'TODAS LAS PRUEBAS PASARON';
end;
$$;

-- ===================== LOGIN (tablas de seguridad) =====================
do $$
declare
    r jsonb;
    i int;
    v_emp char(10);
    v_usr char(10);
begin
    perform sp_usuario_establecer_clave('admin', 'ClaveAdmin2026');
    r := sp_login('admin', 'ClaveAdmin2026', '127.0.0.1');
    assert (r->>'ok')::boolean, 'login admin correcto: ' || r::text;
    assert (r->>'es_admin')::boolean, 'admin debe ser es_admin';
    assert jsonb_array_length(r->'permisos') = (select count(*) from permisos), 'admin con todos los permisos';
    assert fn_usuario_tiene_permiso(r->>'id_usuario', 'CONTABILIDAD', 'APROBAR'), 'admin accede a todo';
    assert fn_usuario_tiene_permiso(r->>'id_usuario', 'CUALQUIERA', 'COSA'), 'admin pasa cualquier permiso';
    assert exists (select 1 from log_auditoria where log_accion = 'LOGIN' and log_ip = '127.0.0.1'), 'log de LOGIN';

    -- clave incorrecta suma intentos
    r := sp_login('admin', 'mala');
    assert not (r->>'ok')::boolean and (r->>'intentos_restantes')::int = 4, 'intento fallido: ' || r::text;
    assert (select usr_intentosfallidos from usuarios where usr_username = 'admin') = 1, 'contador 1';

    -- login correcto reinicia contador
    r := sp_login('ADMIN ', 'ClaveAdmin2026');
    assert (r->>'ok')::boolean and (select usr_intentosfallidos from usuarios where usr_username = 'admin') = 0, 'reinicio contador';

    -- usuario nuevo con rol limitado y bloqueo
    select id_empleado into v_emp from empleados e
    where not exists (select 1 from usuarios u where u.id_empleado = e.id_empleado) limit 1;
    v_usr := sp_usuario_crear(v_emp, 'cajero1', 'Cajero12345', array['CAJERO']);
    r := sp_login('cajero1', 'Cajero12345');
    assert (r->>'ok')::boolean and (r->>'requiere_cambio_clave')::boolean, 'nuevo usuario debe cambiar clave';
    assert not (r->>'es_admin')::boolean, 'cajero no es admin';
    assert not fn_usuario_tiene_permiso(v_usr, 'CONTABILIDAD', 'APROBAR'), 'cajero no aprueba asientos';
    perform sp_cambiar_clave(v_usr, 'Cajero12345', 'NuevaClave999');
    for i in 1..5 loop
        r := sp_login('cajero1', 'equivocada');
    end loop;
    assert (select estado_usr from usuarios where id_usuario = v_usr) = 'BLO', 'bloqueo tras 5 intentos';
    r := sp_login('cajero1', 'NuevaClave999');
    assert not (r->>'ok')::boolean, 'bloqueado no entra aunque la clave sea correcta';
    perform sp_usuario_establecer_clave('cajero1', 'Desbloqueo2026');
    r := sp_login('cajero1', 'Desbloqueo2026');
    assert (r->>'ok')::boolean, 'desbloqueado por el admin';
    assert (select count(*) from log_auditoria where log_accion = 'LOGIN_FAIL') >= 6, 'logs LOGIN_FAIL';
    assert not exists (select 1 from log_auditoria where log_valornuevo ? 'usr_passwordhash'), 'hash nunca en el log';
    raise notice 'LOGIN OK';
end;
$$;

-- ===================== RESERVAS: ATAQUES DESDE LA CLAVE PÚBLICA =====================
create function pg_temp.debe_fallar(p_sql text, p_motivo text) returns void language plpgsql as $f$
begin
    begin
        execute p_sql;
    exception when others then
        return;  -- falló como se esperaba
    end;
    raise exception 'SE ACEPTÓ ALGO QUE DEBÍA RECHAZARSE: %', p_motivo;
end;
$f$;

do $$
declare
    f text := quote_literal((fn_hoy() + 5)::text);
    v_id char(10);
begin
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);

    -- Longitudes gigantes (evitar que tumben el sistema)
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(%L, ''0987451236'', %s, ''20:00'', 2)', repeat('a', 100000), f), 'nombre de 100 000 caracteres');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', %L, %s, ''20:00'', 2)', repeat('9', 5000), f), 'teléfono gigante');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', 2, null, null, %L)', f, repeat('x', 251)), 'nota de 251 caracteres');

    -- Teléfonos ficticios o inválidos
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', %L, %s, ''20:00'', 2)', t, f), 'teléfono ' || t)
    from unnest(array['0999999999', '0900000000', '0912345678', '0987654321', '0911111111', '0919191919',
                      '1234', '099123', 'abcdefghij', '+593999999999', '09912345678', '0187451236', '']) t;

    -- Nombres inválidos
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(%L, ''0987451236'', %s, ''20:00'', 2)', n, f), 'nombre ' || n)
    from unnest(array['', '   ', '<script>alert(1)</script>', 'Ana123', 'aaaaaaa', 'x', '; drop table reservas;--']) n;

    -- Fechas y horas
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %L, ''20:00'', 2)', fn_hoy() - 1), 'ayer');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %L, ''20:00'', 2)', fn_hoy() + 61), 'a más de 60 días');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''03:00'', 2)', f), 'de madrugada');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:07'', 2)', f), 'minuto raro');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', null, ''20:00'', 2)'), 'sin fecha');

    -- Personas
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', %s)', f, n), 'personas ' || n)
    from unnest(array[0, -5, 21, 1000000]) n;

    -- Notas con HTML o enlaces, ocasión inventada, correo inválido
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', 2, null, null, ''<b>hola</b>'')', f), 'nota con HTML');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', 2, null, null, ''visita http://spam.com'')', f), 'nota con enlace');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', 2, null, ''Hackeo'')', f), 'ocasión inventada');
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''Ana'', ''0987451236'', %s, ''20:00'', 2, ''no-es-correo'')', f), 'correo inválido');

    -- Una reserva válida: normaliza el teléfono, fuerza origen WEB e ignora el cliente que mande la web
    v_id := sp_reserva_crear('  maría   josé  ', '+593 98 745 1238', fn_hoy() + 5, '20:30', 4, null, 'Aniversario', 'Mesa tranquila', 'TEL', 'CLI0000001');
    assert (select res_telefono from reservas where id_reserva = v_id) = '0987451238', 'teléfono no normalizado';
    assert (select res_nombre_contacto from reservas where id_reserva = v_id) = 'maría josé', 'nombre no limpiado';
    assert (select res_origen from reservas where id_reserva = v_id) = 'WEB', 'la web pudo cambiar el origen';
    assert (select id_cliente from reservas where id_reserva = v_id) is null, 'la web pudo asignar un cliente';

    -- Duplicado el mismo día y tope de reservas activas por teléfono
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''María'', ''0987451238'', %s, ''21:00'', 2)', f), 'duplicado mismo día');
    perform sp_reserva_crear('María', '0987451238', fn_hoy() + 6, '20:00', 2);
    perform sp_reserva_crear('María', '0987451238', fn_hoy() + 7, '20:00', 2);
    perform pg_temp.debe_fallar(format('select sp_reserva_crear(''María'', ''0987451238'', %L, ''20:00'', 2)', fn_hoy() + 8), 'cuarta reserva activa');

    -- Teléfono fijo y número internacional válidos
    perform sp_reserva_crear('Luis Pérez', '02 254 7381', fn_hoy() + 5, '13:00', 2);
    perform sp_reserva_crear('John O''Neil', '+1 415 555 2671', fn_hoy() + 5, '19:00', 3);

    perform set_config('request.jwt.claims', '', true);
    raise notice 'RESERVAS BLINDADAS OK';
end;
$$;

-- Resumen visible
select 'Menú público (categorías)' as prueba, jsonb_array_length(fn_menu_publico())::text as resultado
union all select 'Platos con receta', count(*)::text from vw_costeo_menu where tiene_receta
union all select 'Platos sin receta', count(*)::text from vw_productos_sin_receta
union all select 'Food cost Picaña %', food_cost_real_pct::text from vw_costeo_menu where producto = 'Picaña'
union all select 'Precio sugerido Picaña', precio_sugerido::text from vw_costeo_menu where producto = 'Picaña'
union all select 'Asientos aprobados', count(*)::text from asientos where estado_asi = 'APR'
union all select 'Registros de auditoría', count(*)::text from log_auditoria;

rollback;
