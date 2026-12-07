/* =========================================================================
   11 · Reglas de facturas (2026-12-07)
   Una factura no se cobra en $0:
   - sp_factura_descuento: el descuento debe ser menor que el subtotal y solo
     se aplica si la factura ya tiene productos.
   - sp_factura_aprobar: con productos, el total debe ser mayor a $0 (la falta
     de productos ya la rechaza el trigger de facturas).
   Se puede ejecutar varias veces. Ya incluido en 06 y en domus_fuego_completo.
   ========================================================================= */

create or replace function sp_factura_descuento(
    p_id_factura char(10), p_descuento numeric, p_es_porcentaje boolean default false, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_factura record;
    v_valor   numeric;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_fac, fac_subtotal into v_factura from facturas where id_factura = p_id_factura for update;
    if v_factura.estado_fac is distinct from 'ABI' then
        raise exception 'Solo se aplican descuentos a facturas en estado Abierto (ABI).';
    end if;
    if coalesce(v_factura.fac_subtotal, 0) <= 0 then
        raise exception 'Agrega productos antes de aplicar un descuento.';
    end if;
    v_valor := round(case when p_es_porcentaje then v_factura.fac_subtotal * p_descuento / 100 else p_descuento end, 2);
    if v_valor < 0 then
        raise exception 'El descuento no puede ser negativo.';
    end if;
    -- Una factura no se cobra en $0: el descuento debe dejar algo por cobrar.
    if v_valor >= v_factura.fac_subtotal then
        raise exception 'El descuento no puede cubrir todo el subtotal: la factura quedaría en $0.';
    end if;
    update facturas set fac_descuento = v_valor where id_factura = p_id_factura;
end;
$$;

create or replace function sp_factura_aprobar(p_id_factura char(10), p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_factura record;
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_fac, fac_total into v_factura from facturas where id_factura = p_id_factura for update;
    if v_factura.estado_fac is distinct from 'ABI' then
        raise exception 'Solo se aprueban facturas en estado Abierto (ABI).';
    end if;
    -- Sin productos lo rechaza el trigger; con productos, el total debe ser mayor a $0.
    if exists (select 1 from proxfac where id_factura = p_id_factura and estado_pxf <> 'ANU')
       and coalesce(v_factura.fac_total, 0) <= 0 then
        raise exception 'El total de la factura es $0: no se puede cobrar.';
    end if;
    update facturas set estado_fac = 'APR' where id_factura = p_id_factura;
end;
$$;
