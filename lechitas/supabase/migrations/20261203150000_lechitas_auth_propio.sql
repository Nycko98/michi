-- Lechitas: login propio (usuario + contraseña, passkeys, sesiones), como MisPagos.
-- Ya no se usa Supabase Auth. Solo el servidor de Next llama a estas funciones,
-- y cada una exige la clave del servidor (se guarda solo su hash sha256).

create extension if not exists pgcrypto with schema extensions;

create table private.lechitas_config (
  id boolean primary key default true check (id),
  clave_hash text not null
);
insert into private.lechitas_config(clave_hash) values ('50c669aed71ad85b7e61a93dc06b9584eb4d2ca156f0efd7706cb40f02fdc421');

-- ---------- quitar Supabase Auth ----------
alter publication supabase_realtime drop table public.lechitas_tomas;
drop policy if exists "ver bebe" on public.lechitas_bebes;
drop policy if exists "editar bebe" on public.lechitas_bebes;
drop policy if exists "ver tomas" on public.lechitas_tomas;
drop policy if exists "anotar tomas" on public.lechitas_tomas;
drop policy if exists "editar tomas" on public.lechitas_tomas;
drop policy if exists "borrar tomas" on public.lechitas_tomas;
drop function if exists public.lechitas_aceptar_invitaciones();
drop table if exists public.lechitas_invitaciones;
drop table if exists public.lechitas_cuidadores;
drop function if exists private.lechitas_es_cuidador(uuid);

-- ---------- tablas ----------
create table public.lechitas_usuarios (
  id uuid primary key default gen_random_uuid(),
  usuario text not null unique check (usuario ~ '^[a-z0-9._-]{3,30}$'),
  nombre text not null,
  password_hash text not null,
  webauthn_id text not null default encode(extensions.gen_random_bytes(32), 'base64'),
  created_at timestamptz not null default now()
);

create table public.lechitas_miembros (
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  usuario_id uuid not null references public.lechitas_usuarios(id) on delete cascade,
  primary key (bebe_id, usuario_id)
);

create table public.lechitas_passkeys (
  id text primary key, -- credential id (base64url)
  usuario_id uuid not null references public.lechitas_usuarios(id) on delete cascade,
  public_key text not null, -- base64url
  contador bigint not null default 0,
  transports text[] not null default '{}',
  nombre text not null,
  created_at timestamptz not null default now(),
  ultimo_uso timestamptz
);
create index on public.lechitas_passkeys(usuario_id);

create table public.lechitas_sesiones (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.lechitas_usuarios(id) on delete cascade,
  token_hash text not null unique,
  metodo text not null,
  dispositivo text,
  ip text,
  created_at timestamptz not null default now(),
  ultimo_uso timestamptz not null default now(),
  expira timestamptz not null
);
create index on public.lechitas_sesiones(usuario_id);

create table public.lechitas_intentos (
  usuario text primary key,
  fallos integer not null default 0,
  bloqueado_hasta timestamptz,
  updated_at timestamptz not null default now()
);

create table public.lechitas_desafios (
  id uuid primary key default gen_random_uuid(),
  challenge text not null,
  tipo text not null check (tipo in ('registro', 'login')),
  usuario_id uuid references public.lechitas_usuarios(id) on delete cascade,
  expira timestamptz not null default now() + interval '5 minutes'
);

create table public.lechitas_altas (
  token_hash text primary key,
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  nombre text not null,
  expira timestamptz not null,
  usado_en timestamptz
);

-- quién anotó: ahora apunta a usuarios propios
alter table public.lechitas_tomas drop constraint if exists lechitas_tomas_registrado_por_fkey;
alter table public.lechitas_tomas alter column registrado_por drop default;
update public.lechitas_tomas set registrado_por = null;
alter table public.lechitas_tomas add constraint lechitas_tomas_registrado_por_fkey
  foreign key (registrado_por) references public.lechitas_usuarios(id) on delete set null;

-- Todo con RLS y sin políticas: nadie lee ni escribe directo con la clave pública.
alter table public.lechitas_usuarios enable row level security;
alter table public.lechitas_miembros enable row level security;
alter table public.lechitas_passkeys enable row level security;
alter table public.lechitas_sesiones enable row level security;
alter table public.lechitas_intentos enable row level security;
alter table public.lechitas_desafios enable row level security;
alter table public.lechitas_altas enable row level security;

-- ---------- helpers privados ----------
create or replace function private.lechitas_check(p_clave text) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if p_clave is null or encode(extensions.digest(p_clave, 'sha256'), 'hex')
     <> (select clave_hash from private.lechitas_config) then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
end $$;

create or replace function private.lechitas_hash(p text) returns text
language sql immutable set search_path = '' as $$ select encode(extensions.digest(p, 'sha256'), 'hex') $$;

create or replace function private.lechitas_miembro(p_usuario uuid, p_bebe uuid) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.lechitas_miembros where usuario_id = p_usuario and bebe_id = p_bebe) then
    raise exception 'sin acceso' using errcode = '42501';
  end if;
end $$;

-- Crea sesión de 90 días y devuelve el token en claro (solo se guarda el hash).
create or replace function private.lechitas_nueva_sesion(p_usuario uuid, p_metodo text, p_dispositivo text, p_ip text)
returns text language plpgsql security definer set search_path = '' as $$
declare v_token text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  insert into public.lechitas_sesiones(usuario_id, token_hash, metodo, dispositivo, ip, expira)
  values (p_usuario, private.lechitas_hash(v_token), p_metodo, left(p_dispositivo, 300), left(p_ip, 64), now() + interval '90 days');
  delete from public.lechitas_sesiones where expira < now();
  return v_token;
end $$;

-- ---------- auth ----------
create or replace function public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_u public.lechitas_usuarios;
  v_i public.lechitas_intentos;
  v_user text := lower(trim(p_usuario));
begin
  perform private.lechitas_check(p_clave);
  select * into v_i from public.lechitas_intentos where usuario = v_user;
  if v_i.bloqueado_hasta is not null and v_i.bloqueado_hasta > now() then
    return jsonb_build_object('error', 'bloqueado', 'hasta', v_i.bloqueado_hasta);
  end if;
  select * into v_u from public.lechitas_usuarios where usuario = v_user;
  if v_u.id is null or v_u.password_hash <> extensions.crypt(p_password, v_u.password_hash) then
    insert into public.lechitas_intentos(usuario, fallos, updated_at) values (v_user, 1, now())
    on conflict (usuario) do update set
      -- tras un bloqueo vencido se parte de cero; al 5.º fallo se bloquea 15 minutos
      fallos = case when public.lechitas_intentos.bloqueado_hasta is not null then 1 else public.lechitas_intentos.fallos + 1 end,
      bloqueado_hasta = case when public.lechitas_intentos.bloqueado_hasta is null and public.lechitas_intentos.fallos + 1 >= 5
                             then now() + interval '15 minutes' end,
      updated_at = now();
    return jsonb_build_object('error', 'credenciales');
  end if;
  delete from public.lechitas_intentos where usuario = v_user;
  return jsonb_build_object('token', private.lechitas_nueva_sesion(v_u.id, 'contraseña', p_dispositivo, p_ip));
end $$;

create or replace function public.lechitas_sesion(p_clave text, p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_s public.lechitas_sesiones; v_u public.lechitas_usuarios;
begin
  perform private.lechitas_check(p_clave);
  select * into v_s from public.lechitas_sesiones where token_hash = private.lechitas_hash(p_token) and expira > now();
  if v_s.id is null then return null; end if;
  if v_s.ultimo_uso < now() - interval '5 minutes' then
    update public.lechitas_sesiones set ultimo_uso = now(), expira = greatest(expira, now() + interval '90 days') where id = v_s.id;
  end if;
  select * into v_u from public.lechitas_usuarios where id = v_s.usuario_id;
  return jsonb_build_object('usuario_id', v_u.id, 'sesion_id', v_s.id, 'usuario', v_u.usuario, 'nombre', v_u.nombre, 'webauthn_id', v_u.webauthn_id);
end $$;

create or replace function public.lechitas_logout(p_clave text, p_token text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_sesiones where token_hash = private.lechitas_hash(p_token);
end $$;

create or replace function public.lechitas_sesiones_listar(p_clave text, p_usuario uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'metodo', metodo, 'dispositivo', dispositivo, 'ip', ip,
           'creada', created_at, 'ultimo_uso', ultimo_uso) order by ultimo_uso desc)
         from public.lechitas_sesiones where usuario_id = p_usuario and expira > now()), '[]'::jsonb);
end $$;

create or replace function public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_sesiones where id = p_sesion and usuario_id = p_usuario;
end $$;

create or replace function public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_hash text;
begin
  perform private.lechitas_check(p_clave);
  select password_hash into v_hash from public.lechitas_usuarios where id = p_usuario;
  if v_hash is null or v_hash <> extensions.crypt(p_actual, v_hash) then return jsonb_build_object('error', 'credenciales'); end if;
  if length(p_nueva) < 8 then return jsonb_build_object('error', 'corta'); end if;
  update public.lechitas_usuarios set password_hash = extensions.crypt(p_nueva, extensions.gen_salt('bf', 12)) where id = p_usuario;
  delete from public.lechitas_sesiones where usuario_id = p_usuario and id <> p_sesion;
  return jsonb_build_object('ok', true);
end $$;

-- ---------- altas por link (solo para la familia) ----------
create or replace function public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer default 7)
returns text language plpgsql security definer set search_path = '' as $$
declare v_token text := encode(extensions.gen_random_bytes(24), 'hex');
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_altas(token_hash, bebe_id, nombre, expira)
  select private.lechitas_hash(v_token), id, p_nombre, now() + make_interval(days => p_dias) from public.lechitas_bebes order by created_at limit 1;
  return v_token;
end $$;

create or replace function public.lechitas_alta_info(p_clave text, p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_a public.lechitas_altas;
begin
  perform private.lechitas_check(p_clave);
  select * into v_a from public.lechitas_altas where token_hash = private.lechitas_hash(p_token) and usado_en is null and expira > now();
  if v_a.token_hash is null then return null; end if;
  return jsonb_build_object('nombre', v_a.nombre, 'bebe', (select nombre from public.lechitas_bebes where id = v_a.bebe_id));
end $$;

create or replace function public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_a public.lechitas_altas; v_id uuid; v_user text := lower(trim(p_usuario));
begin
  perform private.lechitas_check(p_clave);
  select * into v_a from public.lechitas_altas where token_hash = private.lechitas_hash(p_token) and usado_en is null and expira > now() for update;
  if v_a.token_hash is null then return jsonb_build_object('error', 'link'); end if;
  if v_user !~ '^[a-z0-9._-]{3,30}$' then return jsonb_build_object('error', 'usuario_formato'); end if;
  if length(p_password) < 8 then return jsonb_build_object('error', 'corta'); end if;
  if exists (select 1 from public.lechitas_usuarios where usuario = v_user) then return jsonb_build_object('error', 'usuario_tomado'); end if;
  insert into public.lechitas_usuarios(usuario, nombre, password_hash)
  values (v_user, v_a.nombre, extensions.crypt(p_password, extensions.gen_salt('bf', 12))) returning id into v_id;
  insert into public.lechitas_miembros(bebe_id, usuario_id) values (v_a.bebe_id, v_id);
  update public.lechitas_altas set usado_en = now() where token_hash = v_a.token_hash;
  return jsonb_build_object('token', private.lechitas_nueva_sesion(v_id, 'contraseña', p_dispositivo, p_ip));
end $$;

-- ---------- passkeys ----------
create or replace function public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_desafios where expira < now();
  insert into public.lechitas_desafios(challenge, tipo, usuario_id) values (p_challenge, p_tipo, p_usuario) returning id into v_id;
  return v_id;
end $$;

-- Devuelve y elimina el desafío (uso único).
create or replace function public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_d public.lechitas_desafios;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_desafios where id = p_id and tipo = p_tipo and expira > now() returning * into v_d;
  if v_d.id is null then return null; end if;
  return jsonb_build_object('challenge', v_d.challenge, 'usuario_id', v_d.usuario_id);
end $$;

create or replace function public.lechitas_passkeys_listar(p_clave text, p_usuario uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'transports', transports,
           'creada', created_at, 'ultimo_uso', ultimo_uso) order by created_at)
         from public.lechitas_passkeys where usuario_id = p_usuario), '[]'::jsonb);
end $$;

create or replace function public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_passkeys(id, usuario_id, public_key, contador, transports, nombre)
  values (p_id, p_usuario, p_public_key, p_contador, coalesce(p_transports, '{}'), left(p_nombre, 60));
end $$;

create or replace function public.lechitas_passkey_buscar(p_clave text, p_id text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return (select jsonb_build_object('id', id, 'usuario_id', usuario_id, 'public_key', public_key, 'contador', contador, 'transports', transports)
          from public.lechitas_passkeys where id = p_id);
end $$;

-- Tras verificar la firma en el servidor: actualiza el contador y abre sesión.
create or replace function public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text)
returns text language plpgsql security definer set search_path = '' as $$
declare v_u uuid;
begin
  perform private.lechitas_check(p_clave);
  update public.lechitas_passkeys set contador = p_contador, ultimo_uso = now() where id = p_id returning usuario_id into v_u;
  if v_u is null then return null; end if;
  return private.lechitas_nueva_sesion(v_u, 'Face ID / passkey', p_dispositivo, p_ip);
end $$;

create or replace function public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_passkeys where id = p_id and usuario_id = p_usuario;
end $$;

-- ---------- datos ----------
create or replace function public.lechitas_bebe(p_clave text, p_usuario uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return (select jsonb_build_object('id', b.id, 'nombre', b.nombre, 'nacimiento', b.nacimiento, 'meta_ml', b.meta_ml, 'zona_horaria', b.zona_horaria,
            'miembros', (select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre)) from public.lechitas_miembros m2
                          join public.lechitas_usuarios u on u.id = m2.usuario_id where m2.bebe_id = b.id))
          from public.lechitas_bebes b join public.lechitas_miembros m on m.bebe_id = b.id
          where m.usuario_id = p_usuario order by b.created_at limit 1);
end $$;

create or replace function public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'tomada_en', tomada_en, 'ml', ml, 'aprox', aprox, 'registrado_por', registrado_por) order by tomada_en)
         from public.lechitas_tomas where bebe_id = p_bebe), '[]'::jsonb);
end $$;

create or replace function public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamptz, p_ml integer, p_aprox boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v public.lechitas_tomas;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is not null and exists (select 1 from public.lechitas_tomas where id = p_id) then
    update public.lechitas_tomas set tomada_en = p_tomada_en, ml = p_ml, aprox = p_aprox
    where id = p_id and bebe_id = p_bebe returning * into v;
  else
    insert into public.lechitas_tomas(id, bebe_id, tomada_en, ml, aprox, registrado_por)
    values (coalesce(p_id, gen_random_uuid()), p_bebe, p_tomada_en, p_ml, p_aprox, p_usuario) returning * into v;
  end if;
  if v.id is null then raise exception 'toma no encontrada'; end if;
  return jsonb_build_object('id', v.id, 'tomada_en', v.tomada_en, 'ml', v.ml, 'aprox', v.aprox, 'registrado_por', v.registrado_por);
end $$;

create or replace function public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_tomas where id = p_id and bebe_id = p_bebe;
end $$;

create or replace function public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set meta_ml = p_meta where id = p_bebe;
end $$;

create or replace function public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  update public.lechitas_usuarios set nombre = left(trim(p_nombre), 30) where id = p_usuario and length(trim(p_nombre)) > 0;
end $$;

-- Las funciones públicas solo sirven con la clave del servidor.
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
