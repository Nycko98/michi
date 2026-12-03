-- Michi: notificaciones push, suplementos diarios (BioGaia) y avisos programados.

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron;

alter table public.lechitas_bebes add column aviso_tomas_horas numeric(3,1) not null default 3 check (aviso_tomas_horas >= 0 and aviso_tomas_horas <= 12);

create table public.lechitas_push (
  endpoint text primary key,
  usuario_id uuid not null references public.lechitas_usuarios(id) on delete cascade,
  p256dh text not null,
  auth text not null,
  dispositivo text,
  created_at timestamptz not null default now()
);
create index on public.lechitas_push(usuario_id);

create table public.lechitas_suplementos (
  id uuid primary key default gen_random_uuid(),
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  nombre text not null check (length(nombre) between 1 and 40),
  dosis text not null default '' check (length(dosis) <= 60),
  hora_aviso time not null,
  hora_limite time not null,
  activo boolean not null default true,
  created_at timestamptz not null default now()
);
create index on public.lechitas_suplementos(bebe_id);

create table public.lechitas_dosis (
  suplemento_id uuid not null references public.lechitas_suplementos(id) on delete cascade,
  dia date not null,
  dado_en timestamptz not null default now(),
  dado_por uuid references public.lechitas_usuarios(id) on delete set null,
  primary key (suplemento_id, dia)
);

-- Evita repetir un aviso programado.
create table public.lechitas_avisos_enviados (
  clave text primary key,
  enviado_en timestamptz not null default now()
);

alter table public.lechitas_push enable row level security;
alter table public.lechitas_suplementos enable row level security;
alter table public.lechitas_dosis enable row level security;
alter table public.lechitas_avisos_enviados enable row level security;

insert into public.lechitas_suplementos(bebe_id, nombre, dosis, hora_aviso, hora_limite)
select id, 'BioGaia', '', '19:00', '20:00' from public.lechitas_bebes where nombre = 'Michi';

-- ---------- helpers ----------
create or replace function private.lechitas_subs(p_usuarios uuid[]) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('endpoint', endpoint, 'p256dh', p256dh, 'auth', auth)), '[]'::jsonb)
  from public.lechitas_push where usuario_id = any(p_usuarios)
$$;

create or replace function private.lechitas_otros(p_bebe uuid, p_usuario uuid) returns uuid[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(usuario_id), '{}') from public.lechitas_miembros where bebe_id = p_bebe and usuario_id <> p_usuario
$$;

create or replace function private.lechitas_todos(p_bebe uuid) returns uuid[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(usuario_id), '{}') from public.lechitas_miembros where bebe_id = p_bebe
$$;

create or replace function private.lechitas_hhmm(t timestamptz, tz text) returns text
language sql stable set search_path = '' as $$ select regexp_replace(to_char(t at time zone tz, 'HH24:MI'), '^0(\d)', '\1') $$;

-- ---------- suscripciones ----------
create or replace function public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_push(endpoint, usuario_id, p256dh, auth, dispositivo)
  values (p_endpoint, p_usuario, p_p256dh, p_auth, left(p_dispositivo, 300))
  on conflict (endpoint) do update set usuario_id = excluded.usuario_id, p256dh = excluded.p256dh, auth = excluded.auth, dispositivo = excluded.dispositivo;
end $$;

create or replace function public.lechitas_push_borrar(p_clave text, p_endpoint text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_push where endpoint = p_endpoint;
end $$;

create or replace function public.lechitas_push_mias(p_clave text, p_usuario uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return private.lechitas_subs(array[p_usuario]);
end $$;

-- ---------- suplementos ----------
create or replace function public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_tz text; v_hoy date;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select zona_horaria into v_tz from public.lechitas_bebes where id = p_bebe;
  v_hoy := (now() at time zone v_tz)::date;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', s.id, 'nombre', s.nombre, 'dosis', s.dosis, 'activo', s.activo,
      'hora_aviso', to_char(s.hora_aviso, 'HH24:MI'), 'hora_limite', to_char(s.hora_limite, 'HH24:MI'),
      'dado_en', d.dado_en, 'dado_por', u.nombre,
      'historial', (select coalesce(jsonb_agg(to_char(x.dia, 'YYYY-MM-DD') order by x.dia desc), '[]'::jsonb)
                    from public.lechitas_dosis x where x.suplemento_id = s.id and x.dia > v_hoy - 30)
    ) order by s.hora_aviso)
    from public.lechitas_suplementos s
    left join public.lechitas_dosis d on d.suplemento_id = s.id and d.dia = v_hoy
    left join public.lechitas_usuarios u on u.id = d.dado_por
    where s.bebe_id = p_bebe), '[]'::jsonb);
end $$;

create or replace function public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time, p_hora_limite time, p_activo boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_hora_limite <= p_hora_aviso then raise exception 'la hora límite debe ser después del aviso'; end if;
  if p_id is null then
    insert into public.lechitas_suplementos(bebe_id, nombre, dosis, hora_aviso, hora_limite, activo)
    values (p_bebe, trim(p_nombre), trim(coalesce(p_dosis, '')), p_hora_aviso, p_hora_limite, coalesce(p_activo, true));
  else
    update public.lechitas_suplementos set nombre = trim(p_nombre), dosis = trim(coalesce(p_dosis, '')),
      hora_aviso = p_hora_aviso, hora_limite = p_hora_limite, activo = coalesce(p_activo, true)
    where id = p_id and bebe_id = p_bebe;
  end if;
end $$;

create or replace function public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_suplementos where id = p_id and bebe_id = p_bebe;
end $$;

-- Marca la dosis de hoy. Devuelve el aviso para los demás (o error si ya estaba dada).
create or replace function public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_tz text; v_hoy date; v_s public.lechitas_suplementos; v_ya record; v_nombre text; v_bebe text;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into v_s from public.lechitas_suplementos where id = p_suplemento and bebe_id = p_bebe;
  if v_s.id is null then raise exception 'suplemento no encontrado'; end if;
  select zona_horaria, nombre into v_tz, v_bebe from public.lechitas_bebes where id = p_bebe;
  v_hoy := (now() at time zone v_tz)::date;
  select d.dado_en, u.nombre into v_ya from public.lechitas_dosis d left join public.lechitas_usuarios u on u.id = d.dado_por
  where d.suplemento_id = p_suplemento and d.dia = v_hoy;
  if found then
    return jsonb_build_object('error', 'ya_dado', 'por', v_ya.nombre, 'hora', private.lechitas_hhmm(v_ya.dado_en, v_tz));
  end if;
  insert into public.lechitas_dosis(suplemento_id, dia, dado_por) values (p_suplemento, v_hoy, p_usuario);
  select nombre into v_nombre from public.lechitas_usuarios where id = p_usuario;
  return jsonb_build_object('ok', true, 'aviso', jsonb_build_object(
    'titulo', format('%s ✓', v_s.nombre),
    'cuerpo', format('%s le dio el %s a %s a las %s.', v_nombre, v_s.nombre, v_bebe, private.lechitas_hhmm(now(), v_tz)),
    'tag', 'sup-' || v_s.id,
    'subs', private.lechitas_subs(private.lechitas_otros(p_bebe, p_usuario))));
end $$;

create or replace function public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_tz text;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select zona_horaria into v_tz from public.lechitas_bebes where id = p_bebe;
  delete from public.lechitas_dosis d using public.lechitas_suplementos s
  where d.suplemento_id = s.id and s.id = p_suplemento and s.bebe_id = p_bebe and d.dia = (now() at time zone v_tz)::date;
end $$;

create or replace function public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set aviso_tomas_horas = p_horas where id = p_bebe;
end $$;

-- Aviso inmediato a los demás cuando alguien anota una toma nueva.
create or replace function public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_b public.lechitas_bebes; v_t public.lechitas_tomas; v_nombre text; v_total int; v_dia date;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into v_b from public.lechitas_bebes where id = p_bebe;
  select * into v_t from public.lechitas_tomas where id = p_toma and bebe_id = p_bebe;
  if v_t.id is null then return null; end if;
  select nombre into v_nombre from public.lechitas_usuarios where id = p_usuario;
  v_dia := (v_t.tomada_en at time zone v_b.zona_horaria)::date;
  select coalesce(sum(ml), 0) into v_total from public.lechitas_tomas
  where bebe_id = p_bebe and (tomada_en at time zone v_b.zona_horaria)::date = v_dia;
  return jsonb_build_object(
    'titulo', format('%s anotó %s ml', v_nombre, v_t.ml),
    'cuerpo', case when v_total >= v_b.meta_ml then format('Van %s ml. ¡Meta de %s ml cumplida!', v_total, v_b.meta_ml)
                   else format('Van %s de %s ml. Faltan %s ml.', v_total, v_b.meta_ml, v_b.meta_ml - v_total) end,
    'tag', 'toma',
    'subs', private.lechitas_subs(private.lechitas_otros(p_bebe, p_usuario)));
end $$;

-- ---------- avisos programados (los llama el cron cada 5 minutos) ----------
create or replace function public.lechitas_avisos_pendientes(p_clave text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  b public.lechitas_bebes; s public.lechitas_suplementos; t public.lechitas_tomas;
  v_ahora timestamp; v_hoy date; v_out jsonb := '[]'::jsonb; v_clave text; v_total int;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_avisos_enviados where enviado_en < now() - interval '3 days';
  for b in select * from public.lechitas_bebes loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;

    -- suplementos: aviso a la hora y recordatorio en la hora límite si nadie lo marcó
    for s in select * from public.lechitas_suplementos where bebe_id = b.id and activo loop
      if exists (select 1 from public.lechitas_dosis where suplemento_id = s.id and dia = v_hoy) then continue; end if;
      if v_ahora::time >= s.hora_limite and v_ahora::time < s.hora_limite + interval '2 hours' then
        v_clave := format('sup:%s:%s:2', s.id, v_hoy);
        if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
          insert into public.lechitas_avisos_enviados(clave) values (v_clave);
          insert into public.lechitas_avisos_enviados(clave) values (format('sup:%s:%s:1', s.id, v_hoy)) on conflict do nothing;
          v_out := v_out || jsonb_build_object('titulo', format('¿Ya le dieron el %s?', s.nombre),
            'cuerpo', format('Son las %s y nadie marcó el %s de %s.', private.lechitas_hhmm(now(), b.zona_horaria), s.nombre, b.nombre),
            'tag', 'sup-' || s.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
        end if;
      elsif v_ahora::time >= s.hora_aviso and v_ahora::time < s.hora_limite then
        v_clave := format('sup:%s:%s:1', s.id, v_hoy);
        if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
          insert into public.lechitas_avisos_enviados(clave) values (v_clave);
          v_out := v_out || jsonb_build_object('titulo', format('Hora del %s 💧', s.nombre),
            'cuerpo', format('Toca darle el %s a %s%s. Márcalo en la app cuando se lo den.', s.nombre, b.nombre,
                             case when s.dosis <> '' then ' (' || s.dosis || ')' else '' end),
            'tag', 'sup-' || s.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
        end if;
      end if;
    end loop;

    -- tomas: si pasó el intervalo desde la última toma, un aviso por toma
    if b.aviso_tomas_horas > 0 then
      select * into t from public.lechitas_tomas where bebe_id = b.id order by tomada_en desc limit 1;
      if t.id is not null and now() - t.tomada_en >= make_interval(mins => (b.aviso_tomas_horas * 60)::int)
         and now() - t.tomada_en < make_interval(mins => (b.aviso_tomas_horas * 60)::int + 60) then
        v_clave := 'toma:' || t.id;
        if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
          insert into public.lechitas_avisos_enviados(clave) values (v_clave);
          select coalesce(sum(ml), 0) into v_total from public.lechitas_tomas
          where bebe_id = b.id and (tomada_en at time zone b.zona_horaria)::date = v_hoy;
          v_out := v_out || jsonb_build_object(
            'titulo', format('Van %s desde la última toma 🍼',
                             case when b.aviso_tomas_horas = trunc(b.aviso_tomas_horas) then trunc(b.aviso_tomas_horas)::text || ' h'
                                  else replace(b.aviso_tomas_horas::text, '.', ',') || ' h' end),
            'cuerpo', format('Última: %s, %s ml. Hoy van %s de %s ml.', private.lechitas_hhmm(t.tomada_en, b.zona_horaria), t.ml, v_total, b.meta_ml),
            'tag', 'toma', 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
        end if;
      end if;
    end if;
  end loop;
  return v_out;
end $$;

-- Datos del bebé ahora incluyen el intervalo de aviso.
create or replace function public.lechitas_bebe(p_clave text, p_usuario uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return (select jsonb_build_object('id', b.id, 'nombre', b.nombre, 'nacimiento', b.nacimiento, 'meta_ml', b.meta_ml, 'zona_horaria', b.zona_horaria,
            'aviso_tomas_horas', b.aviso_tomas_horas,
            'miembros', (select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre)) from public.lechitas_miembros m2
                          join public.lechitas_usuarios u on u.id = m2.usuario_id where m2.bebe_id = b.id))
          from public.lechitas_bebes b join public.lechitas_miembros m on m.bebe_id = b.id
          where m.usuario_id = p_usuario order by b.created_at limit 1);
end $$;

-- permisos: igual que el resto
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname like 'lechitas\_%' and p.proname <> 'lechitas_touch' loop
    execute format('revoke execute on function %s from public, authenticated', f.sig);
    execute format('grant execute on function %s to anon', f.sig);
  end loop;
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'private' and p.proname like 'lechitas\_%' loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
