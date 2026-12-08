/* =========================================================================
   18 · La entrega esperada de una orden de compra es una fecha, sin hora (2026-12-08)

   Antes era timestamptz: el ERP envía solo el día (2026-12-07), la base lo
   guardaba como 00:00 UTC y en Ecuador se veía "6 dic, 7:00 p. m.".
   Ahora la columna es date: se convierte tomando el día en UTC (el que se
   eligió) y la base no acepta una entrega anterior al día en que se creó la
   orden. sp_compra_crear conserva su firma (la API la llama con timestamptz)
   y rechaza entregas anteriores a hoy con un mensaje claro.

   Dos vistas usan la columna: se quitan y se vuelven a crear igual.
   ========================================================================= */

drop view if exists vw_compras_recepciones;
drop view if exists vw_compras_proveedores;

alter table compras
    alter column oc_fechaentrega type date using (oc_fechaentrega at time zone 'UTC')::date;

alter table compras drop constraint if exists chk_compras_entrega;
alter table compras add constraint chk_compras_entrega
    check (oc_fechaentrega is null or oc_fechaentrega >= (oc_fecha at time zone 'America/Guayaquil')::date);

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

create or replace view vw_compras_recepciones with (security_invoker = on) as
select
    c.id_compra, c.oc_fecha, c.oc_fechaentrega, p.prv_nombre as proveedor, c.oc_total,
    c.estado_oc as estado_compra,
    r.id_recibo, r.rec_descripcion as descripcion_recepcion, r.rec_fechahora as fecha_recepcion,
    r.rec_num_produc as numero_insumos_recibidos, r.estado_rec as estado_recepcion
from compras c
join proveedores p on p.id_proveedor = c.id_proveedor
left join recepciones r on r.id_compra = c.id_compra;

create or replace function sp_compra_crear(
    p_id_proveedor char(10), p_fechaentrega timestamptz default null, p_id_usuario char(10) default null)
returns char(10)
language plpgsql volatile set search_path = public as $$
declare
    v_id char(10);
begin
    perform fn_set_usuario(p_id_usuario);
    if not exists (select 1 from proveedores where id_proveedor = p_id_proveedor and estado_prv = 'ACT') then
        raise exception 'El proveedor % no existe o está inactivo.', p_id_proveedor;
    end if;
    -- La entrega es un día del calendario: se toma la fecha tal como llegó (00:00 UTC = ese día).
    if p_fechaentrega is not null and (p_fechaentrega at time zone 'UTC')::date < fn_hoy() then
        raise exception 'La entrega esperada no puede ser antes de hoy.';
    end if;
    insert into compras (id_proveedor, oc_fechaentrega) values (p_id_proveedor, (p_fechaentrega at time zone 'UTC')::date)
    returning id_compra into v_id;
    return v_id;
end;
$$;
