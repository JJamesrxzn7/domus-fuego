/* =========================================================================
   13 · Insumos que ofrece cada proveedor (2026-12-07)

   No se le pide carne al de vegetales: cada proveedor tiene su lista de
   insumos (tabla insxprv) y la orden de compra solo acepta insumos de esa
   lista. En el ERP la lista se maneja en la ficha del proveedor ("Insumos
   que ofrece") y el formulario "Agregar insumo" de la orden solo muestra
   los insumos de su proveedor.
   ========================================================================= */

create table if not exists insxprv (
    id_proveedor  char(10) not null references proveedores (id_proveedor),
    id_insumo     char(10) not null references insumos (id_insumo),
    constraint pk_insxprv primary key (id_proveedor, id_insumo)
);
create index if not exists idx_insxprv_insumo on insxprv (id_insumo);

alter table insxprv enable row level security;
drop trigger if exists trg_aud_insxprv on insxprv;
create trigger trg_aud_insxprv after insert or update or delete on insxprv
    for each row execute function fn_trg_auditoria();

-- Lista inicial: cada insumo con el proveedor que lo vende.
insert into insxprv (id_proveedor, id_insumo)
select p.id_proveedor, i.id_insumo
from (values
    ('Importadora de Carnes del Plata', array['Carne de res para asar', 'Carne molida de res', 'Colita de cuadril uruguaya', 'Picaña uruguaya',
        'Rib eye uruguayo', 'Chuleta de lomo de cerdo', 'Chuleta de pierna de cerdo']),
    ('Avícola y Embutidos La Sierra', array['Alitas de pollo', 'Filete de pollo', 'Chorizo parrillero', 'Morcilla', 'Salchicha',
        'Tocino (bacon)', 'Huevo']),
    ('Mercado Mayorista Verde Fresco', array['Aguacate', 'Apio', 'Cebolla', 'Champiñón', 'Cilantro', 'Frutilla', 'Hierbabuena', 'Lechuga',
        'Limón', 'Mora', 'Papa', 'Tomate', 'Zanahoria', 'Pulpa de guanábana', 'Pulpa de maracuyá']),
    ('Distribuidora de Licores Andes', array['Amaretto', 'Gin', 'Licor de coco', 'Ron blanco', 'Tequila blanco', 'Triple sec', 'Vino tinto',
        'Vodka', 'Whisky', 'Granadina']),
    ('Distribuidora de Bebidas Norte', array['Agua mineral 500 ml', 'Agua natural 500 ml', 'Agua tónica', 'Club 1L', 'Coca-Cola',
        'Gaseosa personal', 'Ginger ale', 'Pilsener 1L', 'Refresco de toronja', 'Soda', 'Té helado', 'Jugo de naranja', 'Jugo de piña']),
    ('Abastos Gourmet Quito', array['Aceite vegetal', 'Azúcar', 'Crema de leche', 'Leche de coco', 'Mayonesa', 'Pan de hamburguesa',
        'Queso cheddar líquido', 'Queso holandés en láminas', 'Sal', 'Salsa BBQ', 'Salsa Honey Mustard', 'Salsa Jack Daniel''s',
        'Salsa ranch', 'Totopos'])
) as v (proveedor, insumos)
join proveedores p on p.prv_nombre = v.proveedor
join insumos i on i.ins_descripcion = any (v.insumos)
on conflict do nothing;

-- La orden de compra solo acepta insumos que ofrece su proveedor.
create or replace function sp_compra_agregar_insumo(
    p_id_compra char(10), p_id_insumo char(10), p_cantidad numeric, p_valor_unitario numeric,
    p_id_um_compra char(3) default null, p_id_usuario char(10) default null)
returns void
language plpgsql volatile set search_path = public as $$
declare
    v_estado    char(3);
    v_proveedor char(10);
    v_um        char(3);
begin
    perform fn_set_usuario(p_id_usuario);
    select estado_oc, id_proveedor into v_estado, v_proveedor from compras where id_compra = p_id_compra for update;
    if v_estado is distinct from 'ABI' then
        raise exception 'Solo se agregan insumos a órdenes en estado Abierto (ABI).';
    end if;
    select coalesce(p_id_um_compra, id_um_base) into v_um
    from insumos where id_insumo = p_id_insumo and estado_ins = 'ACT';
    if v_um is null then
        raise exception 'El insumo % no existe o está inactivo.', p_id_insumo;
    end if;
    if not exists (select 1 from insxprv where id_proveedor = v_proveedor and id_insumo = p_id_insumo) then
        raise exception 'Este proveedor no ofrece ese insumo. Agrégalo en la ficha del proveedor ("Insumos que ofrece") o pídelo a otro proveedor.';
    end if;
    perform fn_factor_conversion(p_id_insumo, v_um);  -- valida que exista la conversión

    insert into insxoc (id_compra, id_insumo, id_um_compra, ixo_cantidad, ixo_valor)
    values (p_id_compra, p_id_insumo, v_um, p_cantidad, p_valor_unitario)
    on conflict (id_compra, id_insumo) do update
        set id_um_compra = excluded.id_um_compra, ixo_cantidad = excluded.ixo_cantidad, ixo_valor = excluded.ixo_valor;
end;
$$;
