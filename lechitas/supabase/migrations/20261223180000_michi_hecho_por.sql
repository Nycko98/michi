-- Quién lo hizo, aparte de quién lo anotó (tomas, pañales y sueños).
-- hecho_por: alguien de la familia de la bebé. hecho_por_nombre: alguien de fuera ("Abuela").
-- Las dos vacías = lo hizo quien lo anotó (registrado_por), así que los datos de antes no cambian.
-- p_quien en las funciones de guardar: null = no tocar (o "yo" al crear), {} = yo, {"id": uuid} o {"nombre": texto}.

alter table public.lechitas_tomas
  add column hecho_por uuid references public.lechitas_usuarios(id) on delete set null,
  add column hecho_por_nombre text check (char_length(hecho_por_nombre) between 1 and 30),
  add constraint lechitas_tomas_quien_uno check (hecho_por is null or hecho_por_nombre is null);
alter table public.lechitas_panales
  add column hecho_por uuid references public.lechitas_usuarios(id) on delete set null,
  add column hecho_por_nombre text check (char_length(hecho_por_nombre) between 1 and 30),
  add constraint lechitas_panales_quien_uno check (hecho_por is null or hecho_por_nombre is null);
alter table public.lechitas_suenos
  add column hecho_por uuid references public.lechitas_usuarios(id) on delete set null,
  add column hecho_por_nombre text check (char_length(hecho_por_nombre) between 1 and 30),
  add constraint lechitas_suenos_quien_uno check (hecho_por is null or hecho_por_nombre is null);

-- A quién se le cuenta (turnos y resumen): quien lo hizo; alguien de fuera no suma a nadie.
create or replace function private.lechitas_autor(p_registrado uuid, p_hecho uuid, p_nombre text)
returns uuid language sql immutable set search_path = '' as $$
  select case when p_hecho is not null then p_hecho when p_nombre is not null then null else p_registrado end
$$;

-- Lee p_quien y lo valida.
create or replace function private.lechitas_quien(p_bebe uuid, p_quien jsonb, out hecho_por uuid, out hecho_por_nombre text)
language plpgsql stable set search_path = '' as $$
begin
  hecho_por := null; hecho_por_nombre := null;
  if p_quien is null or p_quien = '{}'::jsonb then return; end if;
  if p_quien ? 'id' then
    hecho_por := (p_quien->>'id')::uuid;
    if not exists (select 1 from public.lechitas_miembros m where m.bebe_id = p_bebe and m.usuario_id = hecho_por) then
      raise exception 'quien_no_es_de_la_familia';
    end if;
  elsif p_quien ? 'nombre' then
    hecho_por_nombre := nullif(btrim(p_quien->>'nombre'), '');
    if hecho_por_nombre is null or char_length(hecho_por_nombre) > 30 then raise exception 'quien_nombre_invalido'; end if;
  end if;
end $$;

-- ---------- Tomas ----------
drop function public.lechitas_toma_guardar(text, uuid, uuid, uuid, timestamptz, integer, boolean);
create function public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamptz,
  p_ml integer, p_aprox boolean, p_quien jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.lechitas_tomas; q record;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into q from private.lechitas_quien(p_bebe, p_quien);
  if p_id is not null and exists (select 1 from public.lechitas_tomas where id = p_id) then
    update public.lechitas_tomas set tomada_en = p_tomada_en, ml = p_ml, aprox = p_aprox,
      hecho_por = case when p_quien is null then hecho_por else q.hecho_por end,
      hecho_por_nombre = case when p_quien is null then hecho_por_nombre else q.hecho_por_nombre end
    where id = p_id and bebe_id = p_bebe returning * into v;
  else
    insert into public.lechitas_tomas(id, bebe_id, tomada_en, ml, aprox, registrado_por, hecho_por, hecho_por_nombre)
    values (coalesce(p_id, gen_random_uuid()), p_bebe, p_tomada_en, p_ml, p_aprox, p_usuario, q.hecho_por, q.hecho_por_nombre)
    returning * into v;
  end if;
  if v.id is null then raise exception 'toma no encontrada'; end if;
  return jsonb_build_object('id', v.id, 'tomada_en', v.tomada_en, 'ml', v.ml, 'aprox', v.aprox, 'registrado_por', v.registrado_por,
    'hecho_por', v.hecho_por, 'hecho_por_nombre', v.hecho_por_nombre);
end $$;

create or replace function public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'tomada_en', tomada_en, 'ml', ml, 'aprox', aprox,
           'registrado_por', registrado_por, 'hecho_por', hecho_por, 'hecho_por_nombre', hecho_por_nombre) order by tomada_en)
         from public.lechitas_tomas where bebe_id = p_bebe), '[]'::jsonb);
end $$;

-- ---------- Pañales ----------
drop function public.lechitas_panal_guardar(text, uuid, uuid, uuid, timestamptz, text, text, text, boolean);
create function public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamptz, p_tipo text,
  p_consistencia text default null, p_color text default null, p_mucosidad boolean default false, p_quien jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.lechitas_panales; q record;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into q from private.lechitas_quien(p_bebe, p_quien);
  if p_tipo = 'pipi' then p_consistencia := null; p_color := null; p_mucosidad := false; end if;
  insert into public.lechitas_panales(id, bebe_id, cambiado_en, tipo, consistencia, color, mucosidad, registrado_por, hecho_por, hecho_por_nombre)
  values (coalesce(p_id, gen_random_uuid()), p_bebe, p_en, p_tipo, p_consistencia, p_color, coalesce(p_mucosidad, false), p_usuario,
          q.hecho_por, q.hecho_por_nombre)
  on conflict (id) do update set cambiado_en = excluded.cambiado_en, tipo = excluded.tipo,
    consistencia = excluded.consistencia, color = excluded.color, mucosidad = excluded.mucosidad,
    hecho_por = case when p_quien is null then public.lechitas_panales.hecho_por else excluded.hecho_por end,
    hecho_por_nombre = case when p_quien is null then public.lechitas_panales.hecho_por_nombre else excluded.hecho_por_nombre end
    where public.lechitas_panales.bebe_id = p_bebe
  returning * into v;
  if v.id is null then raise exception 'pañal no encontrado'; end if;
  return jsonb_build_object('id', v.id, 'cambiado_en', v.cambiado_en, 'tipo', v.tipo, 'consistencia', v.consistencia,
    'color', v.color, 'mucosidad', v.mucosidad, 'registrado_por', v.registrado_por,
    'hecho_por', v.hecho_por, 'hecho_por_nombre', v.hecho_por_nombre);
end $$;

create or replace function public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'cambiado_en', cambiado_en, 'tipo', tipo, 'consistencia', consistencia,
           'color', color, 'mucosidad', mucosidad, 'registrado_por', registrado_por,
           'hecho_por', hecho_por, 'hecho_por_nombre', hecho_por_nombre) order by cambiado_en)
         from public.lechitas_panales where bebe_id = p_bebe and cambiado_en > now() - interval '60 days'), '[]'::jsonb);
end $$;

-- ---------- Sueños ----------
create or replace function private.lechitas_sueno_json(s public.lechitas_suenos)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('id', s.id, 'inicio', s.inicio, 'fin', s.fin, 'registrado_por', s.registrado_por,
    'hecho_por', s.hecho_por, 'hecho_por_nombre', s.hecho_por_nombre)
$$;

drop function public.lechitas_sueno_iniciar(text, uuid, uuid, timestamptz);
create function public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamptz, p_quien jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.lechitas_suenos; q record;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into q from private.lechitas_quien(p_bebe, p_quien);
  select * into v from public.lechitas_suenos where bebe_id = p_bebe and fin is null;
  if v.id is not null then return jsonb_build_object('error', 'ya_durmiendo', 'sueno', private.lechitas_sueno_json(v)); end if;
  insert into public.lechitas_suenos(bebe_id, inicio, registrado_por, hecho_por, hecho_por_nombre)
  values (p_bebe, p_en, p_usuario, q.hecho_por, q.hecho_por_nombre) returning * into v;
  return jsonb_build_object('sueno', private.lechitas_sueno_json(v));
end $$;

drop function public.lechitas_sueno_guardar(text, uuid, uuid, uuid, timestamptz, timestamptz);
create function public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamptz,
  p_fin timestamptz, p_quien jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.lechitas_suenos; q record;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into q from private.lechitas_quien(p_bebe, p_quien);
  if p_fin is not null and p_fin <= p_inicio then return jsonb_build_object('error', 'antes_de_inicio'); end if;
  if p_fin is not null and p_fin - p_inicio > interval '18 hours' then return jsonb_build_object('error', 'muy_largo'); end if;
  if exists (select 1 from public.lechitas_suenos s where s.bebe_id = p_bebe and s.id is distinct from p_id
             and tstzrange(s.inicio, coalesce(s.fin, now())) && tstzrange(p_inicio, coalesce(p_fin, now()))) then
    return jsonb_build_object('error', 'se_cruza');
  end if;
  if p_id is null then
    insert into public.lechitas_suenos(bebe_id, inicio, fin, registrado_por, hecho_por, hecho_por_nombre)
    values (p_bebe, p_inicio, p_fin, p_usuario, q.hecho_por, q.hecho_por_nombre) returning * into v;
  else
    update public.lechitas_suenos set inicio = p_inicio, fin = p_fin,
      hecho_por = case when p_quien is null then hecho_por else q.hecho_por end,
      hecho_por_nombre = case when p_quien is null then hecho_por_nombre else q.hecho_por_nombre end
    where id = p_id and bebe_id = p_bebe returning * into v;
  end if;
  if v.id is null then return jsonb_build_object('error', 'no_encontrado'); end if;
  return jsonb_build_object('sueno', private.lechitas_sueno_json(v));
end $$;

-- Mismos permisos que las funciones de antes.
revoke all on function public.lechitas_toma_guardar(text, uuid, uuid, uuid, timestamptz, integer, boolean, jsonb) from public;
revoke all on function public.lechitas_panal_guardar(text, uuid, uuid, uuid, timestamptz, text, text, text, boolean, jsonb) from public;
revoke all on function public.lechitas_sueno_iniciar(text, uuid, uuid, timestamptz, jsonb) from public;
revoke all on function public.lechitas_sueno_guardar(text, uuid, uuid, uuid, timestamptz, timestamptz, jsonb) from public;
grant execute on function public.lechitas_toma_guardar(text, uuid, uuid, uuid, timestamptz, integer, boolean, jsonb) to anon, service_role;
grant execute on function public.lechitas_panal_guardar(text, uuid, uuid, uuid, timestamptz, text, text, text, boolean, jsonb) to anon, service_role;
grant execute on function public.lechitas_sueno_iniciar(text, uuid, uuid, timestamptz, jsonb) to anon, service_role;
grant execute on function public.lechitas_sueno_guardar(text, uuid, uuid, uuid, timestamptz, timestamptz, jsonb) to anon, service_role;
revoke all on function private.lechitas_autor(uuid, uuid, text) from public;
revoke all on function private.lechitas_quien(uuid, jsonb) from public;

-- Turnos y resumen del día: cuenta para quien lo hizo.
CREATE OR REPLACE FUNCTION public.lechitas_aviso_turno(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  b public.lechitas_bebes; v_hoy date; v_mio int; v_min int; v_dif int; v_clave text;
  v_menos uuid[]; v_nombre text; v_cosa text;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into b from public.lechitas_bebes where id = p_bebe;
  if b.aviso_turno = 0 or p_tipo not in ('toma', 'panal') then return null; end if;
  v_hoy := (now() at time zone b.zona_horaria)::date;

  create temp table if not exists _conteo(usuario_id uuid, n int) on commit drop;
  truncate _conteo;
  insert into _conteo
  select m.usuario_id, coalesce((
    case when p_tipo = 'toma' then
      (select count(*) from public.lechitas_tomas t where t.bebe_id = p_bebe and private.lechitas_autor(t.registrado_por, t.hecho_por, t.hecho_por_nombre) = m.usuario_id
         and (t.tomada_en at time zone b.zona_horaria)::date = v_hoy)
    else
      (select count(*) from public.lechitas_panales p where p.bebe_id = p_bebe and private.lechitas_autor(p.registrado_por, p.hecho_por, p.hecho_por_nombre) = m.usuario_id
         and (p.cambiado_en at time zone b.zona_horaria)::date = v_hoy)
    end), 0)
  from public.lechitas_miembros m where m.bebe_id = p_bebe;

  select n into v_mio from _conteo where usuario_id = p_usuario;
  select min(n) into v_min from _conteo where usuario_id <> p_usuario;
  if v_min is null then return null; end if;
  v_dif := v_mio - v_min;
  if v_dif < b.aviso_turno or v_dif % b.aviso_turno <> 0 then return null; end if;

  v_clave := format('turno:%s:%s:%s:%s', p_tipo, v_hoy, p_usuario, v_dif);
  if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then return null; end if;
  insert into public.lechitas_avisos_enviados(clave) values (v_clave);

  select array_agg(usuario_id) into v_menos from _conteo where usuario_id <> p_usuario and n = v_min;
  select nombre into v_nombre from public.lechitas_usuarios where id = p_usuario;
  v_cosa := case when p_tipo = 'toma' then 'tomas' else 'pañales' end;
  return jsonb_build_object(
    'titulo', '🤝 ¿Te toca?',
    'cuerpo', format('%s lleva %s %s hoy y tú %s. %s', v_nombre, v_mio, v_cosa, v_min,
                     case when p_tipo = 'toma' then '¿Te toca la próxima mamadera?' else '¿Te toca el próximo pañal?' end),
    'tag', 'turno-' || p_tipo,
    'subs', private.lechitas_subs(v_menos));
end $function$;

CREATE OR REPLACE FUNCTION private.lechitas_resumen(p_bebe uuid, p_dia date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b public.lechitas_bebes; d0 timestamptz; d1 timestamptz; v_hasta timestamptz;
begin
  select * into b from public.lechitas_bebes where id = p_bebe;
  d0 := p_dia::timestamp at time zone b.zona_horaria;
  d1 := (p_dia + 1)::timestamp at time zone b.zona_horaria;
  v_hasta := least(now(), d1);
  return jsonb_build_object(
    'dia', p_dia, 'nombre', b.nombre, 'meta_ml', b.meta_ml,
    'tomas', (select jsonb_build_object('n', count(*), 'ml', coalesce(sum(ml), 0))
              from public.lechitas_tomas where bebe_id = p_bebe and tomada_en >= d0 and tomada_en < d1),
    'panales', (select jsonb_build_object('n', count(*),
                  'pipi', count(*) filter (where tipo in ('pipi', 'ambos')),
                  'caca', count(*) filter (where tipo in ('caca', 'ambos')))
                from public.lechitas_panales where bebe_id = p_bebe and cambiado_en >= d0 and cambiado_en < d1),
    'sueno', (select jsonb_build_object('n', count(*),
                'min', coalesce(round(sum(extract(epoch from least(coalesce(fin, now()), d1) - greatest(inicio, d0))) / 60), 0))
              from public.lechitas_suenos where bebe_id = p_bebe and inicio < v_hasta and coalesce(fin, now()) > d0),
    'juegos', coalesce((select jsonb_agg(jsonb_build_object('tipo', tipo, 'n', n, 'min', m) order by m desc)
               from (select tipo, count(*) n,
                            round(sum(extract(epoch from least(coalesce(fin, now()), d1) - greatest(inicio, d0))) / 60) m
                     from public.lechitas_actividades where bebe_id = p_bebe and inicio < v_hasta and coalesce(fin, now()) > d0
                     group by tipo) x), '[]'::jsonb),
    'suplementos', coalesce((select jsonb_agg(jsonb_build_object('nombre', s.nombre, 'dado', d.dia is not null,
                     'por', d.dado_por, 'en', d.dado_en) order by s.nombre)
                    from public.lechitas_suplementos s
                    left join public.lechitas_dosis d on d.suplemento_id = s.id and d.dia = p_dia
                    where s.bebe_id = p_bebe and (s.activo or d.dia is not null)), '[]'::jsonb),
    'hitos', coalesce((select jsonb_agg(titulo order by created_at) from public.lechitas_hitos
                       where bebe_id = p_bebe and fecha = p_dia), '[]'::jsonb),
    'miembros', coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre,
        'tomas', (select count(*) from public.lechitas_tomas t where t.bebe_id = p_bebe and private.lechitas_autor(t.registrado_por, t.hecho_por, t.hecho_por_nombre) = u.id and t.tomada_en >= d0 and t.tomada_en < d1),
        'ml', (select coalesce(sum(ml), 0) from public.lechitas_tomas t where t.bebe_id = p_bebe and private.lechitas_autor(t.registrado_por, t.hecho_por, t.hecho_por_nombre) = u.id and t.tomada_en >= d0 and t.tomada_en < d1),
        'panales', (select count(*) from public.lechitas_panales p where p.bebe_id = p_bebe and private.lechitas_autor(p.registrado_por, p.hecho_por, p.hecho_por_nombre) = u.id and p.cambiado_en >= d0 and p.cambiado_en < d1),
        'cacas', (select count(*) from public.lechitas_panales p where p.bebe_id = p_bebe and private.lechitas_autor(p.registrado_por, p.hecho_por, p.hecho_por_nombre) = u.id and p.cambiado_en >= d0 and p.cambiado_en < d1 and p.tipo in ('caca', 'ambos')),
        'suenos', (select count(*) from public.lechitas_suenos s where s.bebe_id = p_bebe and private.lechitas_autor(s.registrado_por, s.hecho_por, s.hecho_por_nombre) = u.id and s.inicio >= d0 and s.inicio < d1),
        'sueno_min', (select coalesce(round(sum(extract(epoch from least(coalesce(s.fin, now()), d1) - greatest(s.inicio, d0))) / 60), 0)
                      from public.lechitas_suenos s where s.bebe_id = p_bebe and private.lechitas_autor(s.registrado_por, s.hecho_por, s.hecho_por_nombre) = u.id and s.inicio < v_hasta and coalesce(s.fin, now()) > d0),
        'juegos', (select count(*) from public.lechitas_actividades a where a.bebe_id = p_bebe and a.registrado_por = u.id and a.inicio >= d0 and a.inicio < d1),
        'actividades', coalesce((select jsonb_agg(jsonb_build_object('tipo', tipo, 'n', n, 'min', m) order by m desc)
               from (select a.tipo, count(*) n,
                            round(sum(extract(epoch from least(coalesce(a.fin, now()), d1) - greatest(a.inicio, d0))) / 60) m
                     from public.lechitas_actividades a where a.bebe_id = p_bebe and a.registrado_por = u.id
                       and a.inicio < v_hasta and coalesce(a.fin, now()) > d0 group by a.tipo) x), '[]'::jsonb),
        'dosis', (select count(*) from public.lechitas_dosis x join public.lechitas_suplementos s on s.id = x.suplemento_id
                  where s.bebe_id = p_bebe and x.dado_por = u.id and x.dia = p_dia),
        'suplementos', coalesce((select jsonb_agg(s.nombre order by s.nombre) from public.lechitas_dosis x
                  join public.lechitas_suplementos s on s.id = x.suplemento_id
                  where s.bebe_id = p_bebe and x.dado_por = u.id and x.dia = p_dia), '[]'::jsonb),
        'hitos', coalesce((select jsonb_agg(h.titulo order by h.created_at) from public.lechitas_hitos h
                  where h.bebe_id = p_bebe and h.registrado_por = u.id and h.fecha = p_dia), '[]'::jsonb)
      ) order by u.nombre)
      from public.lechitas_miembros m join public.lechitas_usuarios u on u.id = m.usuario_id where m.bebe_id = p_bebe), '[]'::jsonb)
  );
end $function$;
