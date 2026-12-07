/* =========================================================================
   DOMUS FUEGO - Parche 09: reservas blindadas (aplicar sobre una base ya creada)
   - Valida en el servidor: longitudes, nombre, teléfonos reales, fecha/hora
     futura y en horario, personas, notas sin HTML, duplicados y ráfagas.
   - Es idempotente: se puede ejecutar más de una vez.
   (En una instalación nueva no hace falta: ya está en domus_fuego_completo.sql)
   ========================================================================= */

insert into parametros (par_clave, par_valor, par_descripcion) values
    ('RESERVA_HORA_INICIO',      '12:00', 'Primera hora aceptada para reservas'),
    ('RESERVA_HORA_FIN',         '22:00', 'Última hora aceptada para reservas'),
    ('RESERVA_MINUTOS_ANTICIPACION', '30', 'Anticipación mínima de una reserva web (minutos)'),
    ('RESERVA_DIAS_MAX',         '60',    'Días hacia adelante que se puede reservar'),
    ('RESERVA_MAX_PERSONAS_WEB', '20',    'Máximo de personas por reserva desde la web'),
    ('RESERVA_MAX_ACTIVAS_TELEFONO', '3', 'Reservas pendientes/confirmadas permitidas por teléfono')
on conflict (par_clave) do nothing;

-- Igual que fn_parametro pero devuelve NULL si la clave no existe (para valores con respaldo).
create or replace function fn_parametro_opcional(p_clave varchar)
returns varchar
language sql
stable
set search_path = public
as $$
    select par_valor from parametros where par_clave = p_clave;
$$;

/* -------------------------------------------------------------------------
   Normaliza y valida un teléfono. Devuelve el número limpio o lanza error.
   Acepta: celular 09XXXXXXXX, fijo 0[2-7]XXXXXXX, +593..., o internacional +XXXXXXXX.
   Rechaza números ficticios: todos iguales, secuencias, pocos dígitos distintos.
   ------------------------------------------------------------------------- */
create or replace function fn_telefono_validar(p_telefono varchar)
returns varchar
language plpgsql
immutable
set search_path = public
as $$
declare
    v_tel varchar;
    v_abonado varchar;
begin
    if p_telefono is null or length(p_telefono) > 20 then
        raise exception 'El teléfono no es válido.' using errcode = 'P0001';
    end if;
    v_tel := regexp_replace(p_telefono, '[\s().-]', '', 'g');
    if v_tel !~ '^\+?\d+$' then
        raise exception 'El teléfono solo puede tener números.' using errcode = 'P0001';
    end if;
    if v_tel like '+593%' then
        v_tel := '0' || substr(v_tel, 5);
    elsif v_tel like '593%' and length(v_tel) in (11, 12) then
        v_tel := '0' || substr(v_tel, 4);
    end if;

    if v_tel ~ '^09\d{8}$' then
        v_abonado := substr(v_tel, 3);        -- 8 dígitos después de 09
    elsif v_tel ~ '^0[2-7]\d{7}$' then
        v_abonado := substr(v_tel, 3);        -- 7 dígitos después del código de provincia
    elsif v_tel ~ '^\+[1-9]\d{7,13}$' then
        v_abonado := substr(v_tel, length(v_tel) - 7);
    else
        raise exception 'Escribe un celular de 10 dígitos (09XXXXXXXX) o un teléfono fijo con su código (02XXXXXXX).'
            using errcode = 'P0001';
    end if;

    if v_abonado ~ '^(\d)\1+$'
       or '0123456789012' like '%' || v_abonado || '%'
       or '9876543210987' like '%' || v_abonado || '%'
       or (select count(distinct d) from unnest(string_to_array(v_abonado, null)) d) < 3 then
        raise exception 'Ese número de teléfono no parece real. Escribe un número donde podamos contactarte.'
            using errcode = 'P0001';
    end if;
    return v_tel;
end;
$$;

/* -------------------------------------------------------------------------
   Crear reserva (web pública con la clave anon, o el sistema administrativo).
   Todas las reglas se validan AQUÍ aunque la web también las valide:
   cualquiera puede llamar a esta función directamente.
   ------------------------------------------------------------------------- */
create or replace function sp_reserva_crear(
    p_nombre_contacto varchar, p_telefono varchar, p_fecha date, p_hora time, p_num_personas int,
    p_mail varchar default null, p_ocasion varchar default null, p_observaciones varchar default null,
    p_origen char(3) default 'WEB', p_id_cliente char(10) default null)
returns char(10)
language plpgsql volatile security definer set search_path = public as $$
declare
    v_id          char(10);
    v_rol         text;
    v_publico     boolean;
    v_nombre      varchar;
    v_telefono    varchar;
    v_mail        varchar;
    v_obs         varchar;
    v_ocasion     varchar;
    v_origen      char(3);
    v_ahora       timestamp;
    v_inicio      time    := coalesce(fn_parametro_opcional('RESERVA_HORA_INICIO'), '12:00')::time;
    v_fin         time    := coalesce(fn_parametro_opcional('RESERVA_HORA_FIN'), '22:00')::time;
    v_anticipa    int     := coalesce(fn_parametro_opcional('RESERVA_MINUTOS_ANTICIPACION'), '30')::int;
    v_dias_max    int     := coalesce(fn_parametro_opcional('RESERVA_DIAS_MAX'), '60')::int;
    v_max_pers    int     := coalesce(fn_parametro_opcional('RESERVA_MAX_PERSONAS_WEB'), '20')::int;
    v_max_activas int     := coalesce(fn_parametro_opcional('RESERVA_MAX_ACTIVAS_TELEFONO'), '3')::int;
begin
    -- ¿Quién llama? La clave pública (anon/authenticated) tiene reglas más estrictas.
    begin
        v_rol := nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role';
    exception when others then
        v_rol := null;
    end;
    v_publico := coalesce(v_rol, '') in ('anon', 'authenticated');
    v_origen  := case when v_publico then 'WEB' else upper(coalesce(p_origen, 'WEB')) end;

    -- 1. Longitudes ANTES de procesar nada (evita cargas gigantes).
    if length(p_nombre_contacto) > 60 or length(p_telefono) > 20 or length(p_mail) > 60
       or length(p_ocasion) > 40 or length(p_observaciones) > 250 then
        raise exception 'Uno de los datos es demasiado largo.' using errcode = 'P0001';
    end if;

    -- 2. Nombre: solo letras, espacios, apóstrofo, punto o guion; al menos 2 letras.
    v_nombre := regexp_replace(trim(coalesce(p_nombre_contacto, '')), '\s+', ' ', 'g');
    if v_nombre = '' then
        raise exception 'El nombre es obligatorio.' using errcode = 'P0001';
    end if;
    if v_nombre !~ '^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ'' .-]+$'
       or length(regexp_replace(v_nombre, '[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ]', '', 'g')) < 2
       or v_nombre ~* '([a-záéíóúñ])\1{3,}' then
        raise exception 'Escribe un nombre válido (solo letras).' using errcode = 'P0001';
    end if;

    -- 3. Teléfono real.
    v_telefono := fn_telefono_validar(p_telefono);

    -- 4. Correo (opcional).
    v_mail := nullif(lower(trim(p_mail)), '');
    if v_mail is not null and v_mail !~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$' then
        raise exception 'El correo electrónico no es válido.' using errcode = 'P0001';
    end if;

    -- 5. Personas.
    if not v_publico then
        v_max_pers := 50;  -- el personal puede registrar grupos grandes
    end if;
    if p_num_personas is null or p_num_personas < 1 or p_num_personas > v_max_pers then
        raise exception 'El número de personas debe estar entre 1 y %.', v_max_pers using errcode = 'P0001';
    end if;

    -- 6. Fecha y hora: nada en el pasado, con anticipación mínima, dentro del horario y del rango.
    if p_fecha is null or p_hora is null then
        raise exception 'La fecha y la hora son obligatorias.' using errcode = 'P0001';
    end if;
    v_ahora := now() at time zone coalesce(fn_parametro_opcional('ZONA_HORARIA'), 'America/Guayaquil');
    if p_fecha + p_hora < v_ahora then
        raise exception 'La fecha y hora elegidas ya pasaron. Elige un horario futuro.' using errcode = 'P0001';
    end if;
    if v_publico and p_fecha + p_hora < v_ahora + make_interval(mins => v_anticipa) then
        raise exception 'Las reservas en línea deben hacerse con al menos % minutos de anticipación.', v_anticipa
            using errcode = 'P0001';
    end if;
    if p_fecha > v_ahora::date + v_dias_max then
        raise exception 'Solo aceptamos reservas hasta % días adelante.', v_dias_max using errcode = 'P0001';
    end if;
    if p_hora < v_inicio or p_hora > v_fin or extract(minute from p_hora)::int % 15 <> 0
       or extract(second from p_hora) <> 0 then
        raise exception 'Elige una hora entre las % y las % (cada 15 o 30 minutos).',
            to_char(v_inicio, 'HH24:MI'), to_char(v_fin, 'HH24:MI') using errcode = 'P0001';
    end if;

    -- 7. Ocasión y observaciones: texto plano, sin etiquetas ni caracteres de control.
    v_ocasion := nullif(trim(p_ocasion), '');
    if v_publico and v_ocasion is not null
       and v_ocasion not in ('Cumpleaños', 'Aniversario', 'Negocios', 'Cita') then
        raise exception 'La ocasión elegida no es válida.' using errcode = 'P0001';
    end if;
    v_obs := nullif(trim(regexp_replace(coalesce(p_observaciones, ''), '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '', 'g')), '');
    if v_obs ~ '[<>{}]' or v_obs ~* '(https?://|www\.)' then
        raise exception 'La nota no puede contener enlaces ni símbolos como < > { }.' using errcode = 'P0001';
    end if;

    -- 8. Antiabuso: duplicados, demasiadas reservas por teléfono y ráfagas desde la web.
    if exists (select 1 from reservas
               where res_telefono = v_telefono and res_fecha = p_fecha and estado_res in ('PEN', 'CNF')) then
        raise exception 'Ya tienes una reserva para ese día. Si necesitas cambiarla, contáctanos con tu código.'
            using errcode = 'P0001';
    end if;
    if (select count(*) from reservas
        where res_telefono = v_telefono and estado_res in ('PEN', 'CNF') and res_fecha >= v_ahora::date) >= v_max_activas then
        raise exception 'Este teléfono ya tiene % reservas pendientes. Espera la confirmación o contáctanos.', v_max_activas
            using errcode = 'P0001';
    end if;
    if v_publico and (select count(*) from reservas
                      where res_origen = 'WEB' and res_fecha_registro > now() - interval '1 minute') >= 20 then
        raise exception 'Estamos recibiendo muchas solicitudes. Inténtalo de nuevo en un minuto.' using errcode = 'P0001';
    end if;

    insert into reservas (id_cliente, res_nombre_contacto, res_telefono, res_mail, res_fecha, res_hora,
                          res_num_personas, res_ocasion, res_observaciones, res_origen)
    values (case when v_publico then null else p_id_cliente end, v_nombre, v_telefono, v_mail, p_fecha, p_hora,
            p_num_personas, v_ocasion, v_obs, v_origen)
    returning id_reserva into v_id;
    return v_id;
end;
$$;

-- Permisos: las funciones auxiliares no quedan expuestas a la clave pública.
revoke execute on function fn_parametro_opcional(varchar) from public, anon;
revoke execute on function fn_telefono_validar(varchar) from public, anon;
grant execute on function fn_parametro_opcional(varchar) to authenticated, service_role;
grant execute on function fn_telefono_validar(varchar) to authenticated, service_role;
grant execute on function sp_reserva_crear(varchar, varchar, date, time, int, varchar, varchar, varchar, char, char) to anon, authenticated, service_role;
