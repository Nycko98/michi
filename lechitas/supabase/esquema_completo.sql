-- Esquema completo de Michi (tablas lechitas_* y schema private) en Supabase, proyecto "proyectos".
-- Generado desde la base el 30 dic 2026. Sin datos ni secretos.
-- Para restaurar en otro Postgres: correr este archivo en una base vacía (como superusuario) y después cargar los datos.
-- Orden: extensiones → schema private → tablas → claves foráneas → índices → RLS → funciones → triggers → permisos → cron.

-- 1. Extensiones que usa (pg_cron y pg_net solo para el aviso cada 5 minutos; supabase_vault y pg_stat_statements son de Supabase)
-- Supabase instala las extensiones en el schema "extensions" y las funciones lo usan (extensions.digest, etc.)
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;
-- Como en Supabase: lo que no lleva schema se busca en public y en extensions (gen_random_bytes, etc.)
set search_path = public, extensions;
-- create extension if not exists pg_cron;   -- si el destino lo tiene
-- create extension if not exists pg_net;    -- si el destino lo tiene

-- 2. Schema privado (funciones auxiliares y configuración, sin acceso para las apps)
create schema if not exists private;

-- En Supabase existen los roles anon, authenticated y service_role. En otro Postgres, créalos antes o quita sus grants:
-- create role anon nologin; create role authenticated nologin; create role service_role nologin;

-- 3. Tablas
create table private.lechitas_config (
  id boolean default true not null,
  clave_hash text not null,
  constraint lechitas_config_pkey PRIMARY KEY (id),
  constraint lechitas_config_id_check CHECK (id)
);

create table private.lechitas_pni (
  codigo text not null,
  meses integer not null,
  nombre text not null,
  detalle text default ''::text not null,
  orden integer not null,
  constraint lechitas_pni_pkey PRIMARY KEY (codigo)
);

create table public.lechitas_actividades (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  tipo text not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone,
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_actividades_pkey PRIMARY KEY (id),
  constraint lechitas_actividades_check CHECK (((fin IS NULL) OR (fin > inicio))),
  constraint lechitas_actividades_check1 CHECK (((fin IS NULL) OR ((fin - inicio) <= '06:00:00'::interval))),
  constraint lechitas_actividades_nota_check CHECK ((length(nota) <= 300)),
  constraint lechitas_actividades_tipo_check CHECK ((tipo = ANY (ARRAY['tummy'::text, 'gimnasio'::text, 'lectura'::text, 'musica'::text, 'bano'::text, 'paseo'::text, 'piel'::text, 'gorjeos'::text, 'estimulacion'::text, 'pantalla'::text, 'otro'::text])))
);

create table public.lechitas_altas (
  token_hash text not null,
  bebe_id uuid not null,
  nombre text not null,
  expira timestamp with time zone not null,
  usado_en timestamp with time zone,
  constraint lechitas_altas_pkey PRIMARY KEY (token_hash)
);

create table public.lechitas_avisos_enviados (
  clave text not null,
  enviado_en timestamp with time zone default now() not null,
  constraint lechitas_avisos_enviados_pkey PRIMARY KEY (clave)
);

create table public.lechitas_bebes (
  id uuid default gen_random_uuid() not null,
  nombre text not null,
  nacimiento date,
  meta_ml integer default 600 not null,
  zona_horaria text default 'America/Santiago'::text not null,
  created_at timestamp with time zone default now() not null,
  aviso_tomas_horas numeric(3,1) default 3 not null,
  aviso_turno integer default 3 not null,
  limite_pantalla integer default 0 not null,
  resumen_hora integer default 22,
  constraint lechitas_bebes_pkey PRIMARY KEY (id),
  constraint lechitas_bebes_aviso_tomas_horas_check CHECK (((aviso_tomas_horas >= (0)::numeric) AND (aviso_tomas_horas <= (12)::numeric))),
  constraint lechitas_bebes_aviso_turno_check CHECK (((aviso_turno >= 0) AND (aviso_turno <= 20))),
  constraint lechitas_bebes_limite_pantalla_check CHECK (((limite_pantalla >= 0) AND (limite_pantalla <= 600))),
  constraint lechitas_bebes_meta_ml_check CHECK (((meta_ml > 0) AND (meta_ml <= 3000))),
  constraint lechitas_bebes_resumen_hora_check CHECK (((resumen_hora >= 0) AND (resumen_hora <= 23)))
);

create table public.lechitas_bolso (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  texto text not null,
  orden integer default 0 not null,
  marcado boolean default false not null,
  marcado_por uuid,
  marcado_en timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_bolso_pkey PRIMARY KEY (id),
  constraint lechitas_bolso_texto_check CHECK (((length(texto) >= 1) AND (length(texto) <= 60)))
);

create table public.lechitas_citas (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  fecha_hora timestamp with time zone not null,
  titulo text not null,
  lugar text default ''::text not null,
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_citas_pkey PRIMARY KEY (id),
  constraint lechitas_citas_lugar_check CHECK ((length(lugar) <= 120)),
  constraint lechitas_citas_nota_check CHECK ((length(nota) <= 500)),
  constraint lechitas_citas_titulo_check CHECK (((length(titulo) >= 1) AND (length(titulo) <= 80)))
);

create table public.lechitas_desafios (
  id uuid default gen_random_uuid() not null,
  challenge text not null,
  tipo text not null,
  usuario_id uuid,
  expira timestamp with time zone default (now() + '00:05:00'::interval) not null,
  constraint lechitas_desafios_pkey PRIMARY KEY (id),
  constraint lechitas_desafios_tipo_check CHECK ((tipo = ANY (ARRAY['registro'::text, 'login'::text])))
);

create table public.lechitas_diario (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  fecha date not null,
  hora time without time zone,
  etiquetas text[] default '{}'::text[] not null,
  que_paso text not null,
  que_funciono text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_diario_pkey PRIMARY KEY (id),
  constraint lechitas_diario_etiquetas_check CHECK ((cardinality(etiquetas) <= 6)),
  constraint lechitas_diario_que_funciono_check CHECK ((length(que_funciono) <= 1500)),
  constraint lechitas_diario_que_paso_check CHECK (((length(TRIM(BOTH FROM que_paso)) >= 1) AND (length(TRIM(BOTH FROM que_paso)) <= 1500)))
);

create table public.lechitas_dosis (
  suplemento_id uuid not null,
  dia date not null,
  dado_en timestamp with time zone default now() not null,
  dado_por uuid,
  constraint lechitas_dosis_pkey PRIMARY KEY (suplemento_id, dia)
);

create table public.lechitas_examenes (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  nombre text not null,
  fecha date not null,
  realizado boolean default true not null,
  resultado text default ''::text not null,
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_examenes_pkey PRIMARY KEY (id),
  constraint lechitas_examenes_nombre_check CHECK (((length(TRIM(BOTH FROM nombre)) >= 1) AND (length(TRIM(BOTH FROM nombre)) <= 80))),
  constraint lechitas_examenes_nota_check CHECK ((length(nota) <= 300)),
  constraint lechitas_examenes_resultado_check CHECK ((length(resultado) <= 1000))
);

create table public.lechitas_hitos (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  fecha date not null,
  titulo text not null,
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_hitos_pkey PRIMARY KEY (id),
  constraint lechitas_hitos_nota_check CHECK ((length(nota) <= 1000)),
  constraint lechitas_hitos_titulo_check CHECK (((length(titulo) >= 1) AND (length(titulo) <= 80)))
);

create table public.lechitas_intentos (
  usuario text not null,
  fallos integer default 0 not null,
  bloqueado_hasta timestamp with time zone,
  updated_at timestamp with time zone default now() not null,
  constraint lechitas_intentos_pkey PRIMARY KEY (usuario)
);

create table public.lechitas_mediciones (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  fecha date not null,
  peso_g integer,
  talla_cm numeric(4,1),
  cabeza_cm numeric(4,1),
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_mediciones_pkey PRIMARY KEY (id),
  constraint lechitas_mediciones_cabeza_cm_check CHECK (((cabeza_cm >= (20)::numeric) AND (cabeza_cm <= (60)::numeric))),
  constraint lechitas_mediciones_check CHECK (((peso_g IS NOT NULL) OR (talla_cm IS NOT NULL) OR (cabeza_cm IS NOT NULL))),
  constraint lechitas_mediciones_nota_check CHECK ((length(nota) <= 500)),
  constraint lechitas_mediciones_peso_g_check CHECK (((peso_g >= 500) AND (peso_g <= 30000))),
  constraint lechitas_mediciones_talla_cm_check CHECK (((talla_cm >= (30)::numeric) AND (talla_cm <= (130)::numeric)))
);

create table public.lechitas_miembros (
  bebe_id uuid not null,
  usuario_id uuid not null,
  constraint lechitas_miembros_pkey PRIMARY KEY (bebe_id, usuario_id)
);

create table public.lechitas_panales (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  cambiado_en timestamp with time zone not null,
  tipo text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  consistencia text,
  color text,
  mucosidad boolean default false not null,
  hecho_por uuid,
  hecho_por_nombre text,
  constraint lechitas_panales_pkey PRIMARY KEY (id),
  constraint lechitas_panales_color_check CHECK ((color = ANY (ARRAY['amarilla'::text, 'verde'::text, 'cafe'::text, 'negra'::text, 'roja'::text, 'blanca'::text]))),
  constraint lechitas_panales_consistencia_check CHECK ((consistencia = ANY (ARRAY['liquida'::text, 'blanda'::text, 'pastosa'::text, 'dura'::text]))),
  constraint lechitas_panales_hecho_por_nombre_check CHECK (((char_length(hecho_por_nombre) >= 1) AND (char_length(hecho_por_nombre) <= 30))),
  constraint lechitas_panales_quien_uno CHECK (((hecho_por IS NULL) OR (hecho_por_nombre IS NULL))),
  constraint lechitas_panales_tipo_check CHECK ((tipo = ANY (ARRAY['pipi'::text, 'caca'::text, 'ambos'::text])))
);

create table public.lechitas_passkeys (
  id text not null,
  usuario_id uuid not null,
  public_key text not null,
  contador bigint default 0 not null,
  transports text[] default '{}'::text[] not null,
  nombre text not null,
  created_at timestamp with time zone default now() not null,
  ultimo_uso timestamp with time zone,
  constraint lechitas_passkeys_pkey PRIMARY KEY (id)
);

create table public.lechitas_push (
  endpoint text not null,
  usuario_id uuid not null,
  p256dh text not null,
  auth text not null,
  dispositivo text,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_push_pkey PRIMARY KEY (endpoint)
);

create table public.lechitas_sesiones (
  id uuid default gen_random_uuid() not null,
  usuario_id uuid not null,
  token_hash text not null,
  metodo text not null,
  dispositivo text,
  ip text,
  created_at timestamp with time zone default now() not null,
  ultimo_uso timestamp with time zone default now() not null,
  expira timestamp with time zone not null,
  constraint lechitas_sesiones_token_hash_key UNIQUE (token_hash),
  constraint lechitas_sesiones_pkey PRIMARY KEY (id)
);

create table public.lechitas_suenos (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  inicio timestamp with time zone not null,
  fin timestamp with time zone,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  hecho_por uuid,
  hecho_por_nombre text,
  constraint lechitas_suenos_pkey PRIMARY KEY (id),
  constraint lechitas_suenos_check CHECK (((fin IS NULL) OR (fin > inicio))),
  constraint lechitas_suenos_check1 CHECK (((fin IS NULL) OR ((fin - inicio) <= '18:00:00'::interval))),
  constraint lechitas_suenos_hecho_por_nombre_check CHECK (((char_length(hecho_por_nombre) >= 1) AND (char_length(hecho_por_nombre) <= 30))),
  constraint lechitas_suenos_quien_uno CHECK (((hecho_por IS NULL) OR (hecho_por_nombre IS NULL)))
);

create table public.lechitas_suplementos (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  nombre text not null,
  dosis text default ''::text not null,
  hora_aviso time without time zone not null,
  hora_limite time without time zone not null,
  activo boolean default true not null,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_suplementos_pkey PRIMARY KEY (id),
  constraint lechitas_suplementos_dosis_check CHECK ((length(dosis) <= 60)),
  constraint lechitas_suplementos_nombre_check CHECK (((length(nombre) >= 1) AND (length(nombre) <= 40)))
);

create table public.lechitas_tomas (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  tomada_en timestamp with time zone not null,
  ml integer not null,
  aprox boolean default false not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  hecho_por uuid,
  hecho_por_nombre text,
  constraint lechitas_tomas_pkey PRIMARY KEY (id),
  constraint lechitas_tomas_hecho_por_nombre_check CHECK (((char_length(hecho_por_nombre) >= 1) AND (char_length(hecho_por_nombre) <= 30))),
  constraint lechitas_tomas_ml_check CHECK (((ml > 0) AND (ml <= 1000))),
  constraint lechitas_tomas_quien_uno CHECK (((hecho_por IS NULL) OR (hecho_por_nombre IS NULL)))
);

create table public.lechitas_usuarios (
  id uuid default gen_random_uuid() not null,
  usuario text not null,
  nombre text not null,
  password_hash text not null,
  webauthn_id text default encode(gen_random_bytes(32), 'base64'::text) not null,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_usuarios_usuario_key UNIQUE (usuario),
  constraint lechitas_usuarios_pkey PRIMARY KEY (id),
  constraint lechitas_usuarios_usuario_check CHECK ((usuario ~ '^[a-z0-9._-]{3,30}$'::text))
);

create table public.lechitas_vacunas (
  bebe_id uuid not null,
  codigo text not null,
  puesta_en date not null,
  nota text default ''::text not null,
  registrado_por uuid,
  constraint lechitas_vacunas_pkey PRIMARY KEY (bebe_id, codigo),
  constraint lechitas_vacunas_nota_check CHECK ((length(nota) <= 300))
);

create table public.lechitas_vacunas_extra (
  id uuid default gen_random_uuid() not null,
  bebe_id uuid not null,
  nombre text not null,
  dosis text default ''::text not null,
  fecha date not null,
  puesta boolean default true not null,
  nota text default ''::text not null,
  registrado_por uuid,
  created_at timestamp with time zone default now() not null,
  constraint lechitas_vacunas_extra_pkey PRIMARY KEY (id),
  constraint lechitas_vacunas_extra_dosis_check CHECK ((length(dosis) <= 40)),
  constraint lechitas_vacunas_extra_nombre_check CHECK (((length(TRIM(BOTH FROM nombre)) >= 1) AND (length(TRIM(BOTH FROM nombre)) <= 60))),
  constraint lechitas_vacunas_extra_nota_check CHECK ((length(nota) <= 300))
);

-- 4. Claves foráneas (después de crear todas las tablas)
alter table public.lechitas_actividades add constraint lechitas_actividades_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_actividades add constraint lechitas_actividades_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_altas add constraint lechitas_altas_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_bolso add constraint lechitas_bolso_marcado_por_fkey FOREIGN KEY (marcado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_bolso add constraint lechitas_bolso_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_citas add constraint lechitas_citas_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_citas add constraint lechitas_citas_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_desafios add constraint lechitas_desafios_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES lechitas_usuarios(id) ON DELETE CASCADE;
alter table public.lechitas_diario add constraint lechitas_diario_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_diario add constraint lechitas_diario_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_dosis add constraint lechitas_dosis_suplemento_id_fkey FOREIGN KEY (suplemento_id) REFERENCES lechitas_suplementos(id) ON DELETE CASCADE;
alter table public.lechitas_dosis add constraint lechitas_dosis_dado_por_fkey FOREIGN KEY (dado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_examenes add constraint lechitas_examenes_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_examenes add constraint lechitas_examenes_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_hitos add constraint lechitas_hitos_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_hitos add constraint lechitas_hitos_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_mediciones add constraint lechitas_mediciones_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_mediciones add constraint lechitas_mediciones_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_miembros add constraint lechitas_miembros_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_miembros add constraint lechitas_miembros_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES lechitas_usuarios(id) ON DELETE CASCADE;
alter table public.lechitas_panales add constraint lechitas_panales_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_panales add constraint lechitas_panales_hecho_por_fkey FOREIGN KEY (hecho_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_panales add constraint lechitas_panales_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_passkeys add constraint lechitas_passkeys_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES lechitas_usuarios(id) ON DELETE CASCADE;
alter table public.lechitas_push add constraint lechitas_push_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES lechitas_usuarios(id) ON DELETE CASCADE;
alter table public.lechitas_sesiones add constraint lechitas_sesiones_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES lechitas_usuarios(id) ON DELETE CASCADE;
alter table public.lechitas_suenos add constraint lechitas_suenos_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_suenos add constraint lechitas_suenos_hecho_por_fkey FOREIGN KEY (hecho_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_suenos add constraint lechitas_suenos_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_suplementos add constraint lechitas_suplementos_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_tomas add constraint lechitas_tomas_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_tomas add constraint lechitas_tomas_hecho_por_fkey FOREIGN KEY (hecho_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_tomas add constraint lechitas_tomas_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_vacunas add constraint lechitas_vacunas_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_vacunas add constraint lechitas_vacunas_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;
alter table public.lechitas_vacunas_extra add constraint lechitas_vacunas_extra_registrado_por_fkey FOREIGN KEY (registrado_por) REFERENCES lechitas_usuarios(id) ON DELETE SET NULL;
alter table public.lechitas_vacunas_extra add constraint lechitas_vacunas_extra_bebe_id_fkey FOREIGN KEY (bebe_id) REFERENCES lechitas_bebes(id) ON DELETE CASCADE;

-- 5. Índices
CREATE UNIQUE INDEX lechitas_actividades_abierta ON public.lechitas_actividades USING btree (bebe_id) WHERE (fin IS NULL);
CREATE INDEX lechitas_actividades_bebe_id_inicio_idx ON public.lechitas_actividades USING btree (bebe_id, inicio);
CREATE INDEX lechitas_actividades_registrado_por_idx ON public.lechitas_actividades USING btree (registrado_por);
CREATE INDEX lechitas_bolso_bebe_id_orden_idx ON public.lechitas_bolso USING btree (bebe_id, orden);
CREATE INDEX lechitas_bolso_marcado_por_idx ON public.lechitas_bolso USING btree (marcado_por);
CREATE INDEX lechitas_citas_bebe_id_fecha_hora_idx ON public.lechitas_citas USING btree (bebe_id, fecha_hora);
CREATE INDEX lechitas_citas_registrado_por_idx ON public.lechitas_citas USING btree (registrado_por);
CREATE INDEX lechitas_diario_bebe ON public.lechitas_diario USING btree (bebe_id, fecha DESC);
CREATE INDEX lechitas_examenes_bebe ON public.lechitas_examenes USING btree (bebe_id, fecha);
CREATE INDEX lechitas_hitos_bebe_id_fecha_idx ON public.lechitas_hitos USING btree (bebe_id, fecha);
CREATE INDEX lechitas_hitos_registrado_por_idx ON public.lechitas_hitos USING btree (registrado_por);
CREATE INDEX lechitas_mediciones_bebe_id_fecha_idx ON public.lechitas_mediciones USING btree (bebe_id, fecha);
CREATE INDEX lechitas_mediciones_registrado_por_idx ON public.lechitas_mediciones USING btree (registrado_por);
CREATE INDEX lechitas_panales_bebe_id_cambiado_en_idx ON public.lechitas_panales USING btree (bebe_id, cambiado_en);
CREATE INDEX lechitas_panales_registrado_por_idx ON public.lechitas_panales USING btree (registrado_por);
CREATE INDEX lechitas_passkeys_usuario_id_idx ON public.lechitas_passkeys USING btree (usuario_id);
CREATE INDEX lechitas_push_usuario_id_idx ON public.lechitas_push USING btree (usuario_id);
CREATE INDEX lechitas_sesiones_usuario_id_idx ON public.lechitas_sesiones USING btree (usuario_id);
CREATE UNIQUE INDEX lechitas_suenos_abierto ON public.lechitas_suenos USING btree (bebe_id) WHERE (fin IS NULL);
CREATE INDEX lechitas_suenos_bebe_id_inicio_idx ON public.lechitas_suenos USING btree (bebe_id, inicio);
CREATE INDEX lechitas_suenos_registrado_por_idx ON public.lechitas_suenos USING btree (registrado_por);
CREATE INDEX lechitas_suplementos_bebe_id_idx ON public.lechitas_suplementos USING btree (bebe_id);
CREATE INDEX lechitas_tomas_bebe_id_tomada_en_idx ON public.lechitas_tomas USING btree (bebe_id, tomada_en);
CREATE INDEX lechitas_tomas_registrado_por_idx ON public.lechitas_tomas USING btree (registrado_por);
CREATE INDEX lechitas_vacunas_extra_bebe ON public.lechitas_vacunas_extra USING btree (bebe_id, fecha);
CREATE INDEX lechitas_vacunas_registrado_por_idx ON public.lechitas_vacunas USING btree (registrado_por);

-- 6. RLS: activado y sin políticas, así que nadie lee las tablas directo; todo pasa por las funciones SECURITY DEFINER
alter table private.lechitas_pni enable row level security;
alter table public.lechitas_actividades enable row level security;
alter table public.lechitas_altas enable row level security;
alter table public.lechitas_avisos_enviados enable row level security;
alter table public.lechitas_bebes enable row level security;
alter table public.lechitas_bolso enable row level security;
alter table public.lechitas_citas enable row level security;
alter table public.lechitas_desafios enable row level security;
alter table public.lechitas_diario enable row level security;
alter table public.lechitas_dosis enable row level security;
alter table public.lechitas_examenes enable row level security;
alter table public.lechitas_hitos enable row level security;
alter table public.lechitas_intentos enable row level security;
alter table public.lechitas_mediciones enable row level security;
alter table public.lechitas_miembros enable row level security;
alter table public.lechitas_panales enable row level security;
alter table public.lechitas_passkeys enable row level security;
alter table public.lechitas_push enable row level security;
alter table public.lechitas_sesiones enable row level security;
alter table public.lechitas_suenos enable row level security;
alter table public.lechitas_suplementos enable row level security;
alter table public.lechitas_tomas enable row level security;
alter table public.lechitas_usuarios enable row level security;
alter table public.lechitas_vacunas enable row level security;
alter table public.lechitas_vacunas_extra enable row level security;

-- 7. Funciones (97). Las de public piden la clave del servidor (p_clave) y solo las ejecutan anon y service_role.
-- public.lechitas_actividad_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_actividad_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_actividades where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_actividad_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tipo text, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_actividad_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tipo text, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_nota text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.lechitas_actividades;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_fin is not null and p_fin <= p_inicio then return jsonb_build_object('error', 'antes_de_inicio'); end if;
  if p_fin is not null and p_fin - p_inicio > interval '6 hours' then return jsonb_build_object('error', 'muy_largo'); end if;
  if p_id is null then
    insert into public.lechitas_actividades(bebe_id, tipo, inicio, fin, nota, registrado_por)
    values (p_bebe, p_tipo, p_inicio, p_fin, trim(coalesce(p_nota, '')), p_usuario) returning * into v;
  else
    update public.lechitas_actividades set tipo = p_tipo, inicio = p_inicio, fin = p_fin, nota = trim(coalesce(p_nota, ''))
    where id = p_id and bebe_id = p_bebe returning * into v;
  end if;
  if v.id is null then return jsonb_build_object('error', 'no_encontrada'); end if;
  return jsonb_build_object('actividad', private.lechitas_act_json(v));
end $function$
;

-- public.lechitas_actividad_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text, p_en timestamp with time zone)
CREATE OR REPLACE FUNCTION public.lechitas_actividad_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text, p_en timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.lechitas_actividades;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into v from public.lechitas_actividades where bebe_id = p_bebe and fin is null;
  if v.id is not null then return jsonb_build_object('error', 'en_curso', 'actividad', private.lechitas_act_json(v)); end if;
  insert into public.lechitas_actividades(bebe_id, tipo, inicio, registrado_por) values (p_bebe, p_tipo, p_en, p_usuario) returning * into v;
  return jsonb_build_object('actividad', private.lechitas_act_json(v));
end $function$
;

-- public.lechitas_actividad_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone)
CREATE OR REPLACE FUNCTION public.lechitas_actividad_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.lechitas_actividades;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into v from public.lechitas_actividades where bebe_id = p_bebe and fin is null;
  if v.id is null then return jsonb_build_object('error', 'sin_curso'); end if;
  if p_en <= v.inicio then return jsonb_build_object('error', 'antes_de_inicio'); end if;
  if p_en - v.inicio > interval '6 hours' then return jsonb_build_object('error', 'muy_largo'); end if;
  update public.lechitas_actividades set fin = p_en where id = v.id returning * into v;
  return jsonb_build_object('actividad', private.lechitas_act_json(v));
end $function$
;

-- public.lechitas_actividades_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_actividades_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(private.lechitas_act_json(a) order by a.inicio)
         from public.lechitas_actividades a where a.bebe_id = p_bebe and (a.fin is null or a.fin > now() - interval '45 days')), '[]'::jsonb);
end $function$
;

-- public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
CREATE OR REPLACE FUNCTION public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer)
CREATE OR REPLACE FUNCTION public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer DEFAULT 7)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_token text := encode(extensions.gen_random_bytes(24), 'hex');
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_altas(token_hash, bebe_id, nombre, expira)
  select private.lechitas_hash(v_token), id, p_nombre, now() + make_interval(days => p_dias) from public.lechitas_bebes order by created_at limit 1;
  return v_token;
end $function$
;

-- public.lechitas_alta_info(p_clave text, p_token text)
CREATE OR REPLACE FUNCTION public.lechitas_alta_info(p_clave text, p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_a public.lechitas_altas;
begin
  perform private.lechitas_check(p_clave);
  select * into v_a from public.lechitas_altas where token_hash = private.lechitas_hash(p_token) and usado_en is null and expira > now();
  if v_a.token_hash is null then return null; end if;
  return jsonb_build_object('nombre', v_a.nombre, 'bebe', (select nombre from public.lechitas_bebes where id = v_a.bebe_id));
end $function$
;

-- public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric)
CREATE OR REPLACE FUNCTION public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set aviso_tomas_horas = p_horas where id = p_bebe;
end $function$
;

-- public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid)
CREATE OR REPLACE FUNCTION public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_aviso_turno(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text)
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
end $function$
;

-- public.lechitas_aviso_turno_config(p_clave text, p_usuario uuid, p_bebe uuid, p_n integer)
CREATE OR REPLACE FUNCTION public.lechitas_aviso_turno_config(p_clave text, p_usuario uuid, p_bebe uuid, p_n integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set aviso_turno = p_n where id = p_bebe;
end $function$
;

-- public.lechitas_avisos_pendientes(p_clave text)
CREATE OR REPLACE FUNCTION public.lechitas_avisos_pendientes(p_clave text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  b public.lechitas_bebes; s public.lechitas_suplementos; t public.lechitas_tomas;
  v_ahora timestamp; v_hoy date; v_out jsonb := '[]'::jsonb; v_clave text; v_total int;
  v_turno time; v_quedan int;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_avisos_enviados where enviado_en < now() - interval '3 days';
  for b in select * from public.lechitas_bebes loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;
    for s in select * from public.lechitas_suplementos where bebe_id = b.id and activo loop
      if exists (select 1 from public.lechitas_dosis where suplemento_id = s.id and dia = v_hoy) then continue; end if;
      if v_ahora::time < s.hora_aviso then continue; end if;
      v_turno := private.lechitas_turno_suplemento(s.hora_aviso, v_ahora::time);
      -- Solo el turno que acaba de empezar (el cron corre cada 5 minutos).
      if v_turno is null or v_ahora::time - v_turno > interval '14 min' then continue; end if;
      v_clave := format('sup:%s:%s:%s', s.id, v_hoy, to_char(v_turno, 'HH24MI'));
      if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then continue; end if;
      insert into public.lechitas_avisos_enviados(clave) values (v_clave);
      if v_turno = s.hora_aviso then
        v_out := v_out || jsonb_build_object('titulo', format('Hora del %s 💧', s.nombre),
          'cuerpo', format('Toca darle el %s a %s%s. Márcalo en la app cuando se lo den.', s.nombre, b.nombre,
                           case when s.dosis <> '' then ' (' || s.dosis || ')' else '' end),
          'tag', 'sup-' || s.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
      elsif v_turno < time '22:00' then
        v_out := v_out || jsonb_build_object('titulo', format('¿Ya le dieron el %s?', s.nombre),
          'cuerpo', format('Son las %s y nadie marcó el %s de %s.', private.lechitas_hhmm(now(), b.zona_horaria), s.nombre, b.nombre),
          'tag', 'sup-' || s.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
      else
        v_quedan := ceil(extract(epoch from (time '23:59:59' - v_ahora::time)) / 60);
        v_out := v_out || jsonb_build_object('titulo', format('Falta el %s de hoy ⏰', s.nombre),
          'cuerpo', format('Quedan %s min para que termine el día y nadie ha marcado el %s de %s.',
                           v_quedan, s.nombre, b.nombre),
          'tag', 'sup-' || s.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
      end if;
    end loop;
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
  return v_out || private.lechitas_avisos_salud() || private.lechitas_avisos_pantalla() || private.lechitas_avisos_resumen() || private.lechitas_avisos_vacunas_extra() || private.lechitas_avisos_examenes();
end $function$
;

-- public.lechitas_bebe(p_clave text, p_usuario uuid)
CREATE OR REPLACE FUNCTION public.lechitas_bebe(p_clave text, p_usuario uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  return (select jsonb_build_object('id', b.id, 'nombre', b.nombre, 'nacimiento', b.nacimiento, 'meta_ml', b.meta_ml, 'zona_horaria', b.zona_horaria,
            'aviso_tomas_horas', b.aviso_tomas_horas, 'aviso_turno', b.aviso_turno, 'limite_pantalla', b.limite_pantalla,
            'resumen_hora', b.resumen_hora,
            'miembros', (select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre)) from public.lechitas_miembros m2
                          join public.lechitas_usuarios u on u.id = m2.usuario_id where m2.bebe_id = b.id))
          from public.lechitas_bebes b join public.lechitas_miembros m on m.bebe_id = b.id
          where m.usuario_id = p_usuario order by b.created_at limit 1);
end $function$
;

-- public.lechitas_bolso_accion(p_clave text, p_usuario uuid, p_bebe uuid, p_accion text, p_id uuid, p_texto text)
CREATE OR REPLACE FUNCTION public.lechitas_bolso_accion(p_clave text, p_usuario uuid, p_bebe uuid, p_accion text, p_id uuid, p_texto text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  case p_accion
    when 'marcar' then
      update public.lechitas_bolso set marcado = true, marcado_por = p_usuario, marcado_en = now() where id = p_id and bebe_id = p_bebe;
    when 'desmarcar' then
      update public.lechitas_bolso set marcado = false, marcado_por = null, marcado_en = null where id = p_id and bebe_id = p_bebe;
    when 'agregar' then
      insert into public.lechitas_bolso(bebe_id, texto, orden)
      values (p_bebe, trim(p_texto), coalesce((select max(orden) + 1 from public.lechitas_bolso where bebe_id = p_bebe), 1));
    when 'renombrar' then
      update public.lechitas_bolso set texto = trim(p_texto) where id = p_id and bebe_id = p_bebe;
    when 'borrar' then
      delete from public.lechitas_bolso where id = p_id and bebe_id = p_bebe;
    when 'reiniciar' then
      update public.lechitas_bolso set marcado = false, marcado_por = null, marcado_en = null where bebe_id = p_bebe;
    else raise exception 'acción inválida';
  end case;
end $function$
;

-- public.lechitas_bolso_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_bolso_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'texto', x.texto, 'marcado', x.marcado, 'marcado_por', u.nombre,
           'marcado_en', x.marcado_en) order by x.orden, x.created_at)
         from public.lechitas_bolso x left join public.lechitas_usuarios u on u.id = x.marcado_por where x.bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid)
CREATE OR REPLACE FUNCTION public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_hash text;
begin
  perform private.lechitas_check(p_clave);
  select password_hash into v_hash from public.lechitas_usuarios where id = p_usuario;
  if v_hash is null or v_hash <> extensions.crypt(p_actual, v_hash) then return jsonb_build_object('error', 'credenciales'); end if;
  if length(p_nueva) < 8 then return jsonb_build_object('error', 'corta'); end if;
  update public.lechitas_usuarios set password_hash = extensions.crypt(p_nueva, extensions.gen_salt('bf', 12)) where id = p_usuario;
  delete from public.lechitas_sesiones where usuario_id = p_usuario and id <> p_sesion;
  return jsonb_build_object('ok', true);
end $function$
;

-- public.lechitas_cita_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_cita_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_citas where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_cita_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha_hora timestamp with time zone, p_titulo text, p_lugar text, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_cita_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha_hora timestamp with time zone, p_titulo text, p_lugar text, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_citas(bebe_id, fecha_hora, titulo, lugar, nota, registrado_por)
    values (p_bebe, p_fecha_hora, trim(p_titulo), trim(coalesce(p_lugar, '')), trim(coalesce(p_nota, '')), p_usuario);
  else
    update public.lechitas_citas set fecha_hora = p_fecha_hora, titulo = trim(p_titulo), lugar = trim(coalesce(p_lugar, '')),
      nota = trim(coalesce(p_nota, '')) where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_citas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_citas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'fecha_hora', fecha_hora, 'titulo', titulo, 'lugar', lugar, 'nota', nota)
           order by fecha_hora)
         from public.lechitas_citas where bebe_id = p_bebe and fecha_hora > now() - interval '180 days'), '[]'::jsonb);
end $function$
;

-- public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text)
CREATE OR REPLACE FUNCTION public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_d public.lechitas_desafios;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_desafios where id = p_id and tipo = p_tipo and expira > now() returning * into v_d;
  if v_d.id is null then return null; end if;
  return jsonb_build_object('challenge', v_d.challenge, 'usuario_id', v_d.usuario_id);
end $function$
;

-- public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid)
CREATE OR REPLACE FUNCTION public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id uuid;
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_desafios where expira < now();
  insert into public.lechitas_desafios(challenge, tipo, usuario_id) values (p_challenge, p_tipo, p_usuario) returning id into v_id;
  return v_id;
end $function$
;

-- public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_diario where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text)
CREATE OR REPLACE FUNCTION public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_diario(bebe_id, fecha, hora, etiquetas, que_paso, que_funciono, registrado_por)
    values (p_bebe, p_fecha, p_hora, coalesce(p_etiquetas, '{}'), trim(p_que_paso), trim(coalesce(p_que_funciono, '')), p_usuario);
  else
    update public.lechitas_diario set fecha = p_fecha, hora = p_hora, etiquetas = coalesce(p_etiquetas, '{}'),
      que_paso = trim(p_que_paso), que_funciono = trim(coalesce(p_que_funciono, '')) where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'fecha', fecha, 'hora', to_char(hora, 'HH24:MI'),
            'etiquetas', etiquetas, 'que_paso', que_paso, 'que_funciono', que_funciono, 'registrado_por', registrado_por)
            order by fecha desc, hora desc nulls last, created_at desc)
          from public.lechitas_diario where bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid)
CREATE OR REPLACE FUNCTION public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_tz text;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select zona_horaria into v_tz from public.lechitas_bebes where id = p_bebe;
  delete from public.lechitas_dosis d using public.lechitas_suplementos s
  where d.suplemento_id = s.id and s.id = p_suplemento and s.bebe_id = p_bebe and d.dia = (now() at time zone v_tz)::date;
end $function$
;

-- public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid)
CREATE OR REPLACE FUNCTION public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_examenes where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_examenes(bebe_id, nombre, fecha, realizado, resultado, nota, registrado_por)
    values (p_bebe, trim(p_nombre), p_fecha, p_realizado, trim(coalesce(p_resultado, '')), trim(coalesce(p_nota, '')), p_usuario);
  else
    update public.lechitas_examenes set nombre = trim(p_nombre), fecha = p_fecha, realizado = p_realizado,
      resultado = trim(coalesce(p_resultado, '')), nota = trim(coalesce(p_nota, '')) where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'fecha', fecha, 'realizado', realizado,
            'resultado', resultado, 'nota', nota, 'registrado_por', registrado_por) order by fecha desc, created_at desc)
          from public.lechitas_examenes where bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_hito_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_hito_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_hitos where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_hito_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_titulo text, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_hito_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_titulo text, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_hitos(bebe_id, fecha, titulo, nota, registrado_por)
    values (p_bebe, p_fecha, trim(p_titulo), trim(coalesce(p_nota, '')), p_usuario);
  else
    update public.lechitas_hitos set fecha = p_fecha, titulo = trim(p_titulo), nota = trim(coalesce(p_nota, ''))
    where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_hitos_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_hitos_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'fecha', to_char(h.fecha, 'YYYY-MM-DD'), 'titulo', h.titulo, 'nota', h.nota,
           'registrado_por', u.nombre) order by h.fecha desc, h.created_at desc)
         from public.lechitas_hitos h left join public.lechitas_usuarios u on u.id = h.registrado_por
         where h.bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer)
CREATE OR REPLACE FUNCTION public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set limite_pantalla = p_min where id = p_bebe;
end $function$
;

-- public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
CREATE OR REPLACE FUNCTION public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
      fallos = case when public.lechitas_intentos.bloqueado_hasta is not null then 1 else public.lechitas_intentos.fallos + 1 end,
      bloqueado_hasta = case when public.lechitas_intentos.bloqueado_hasta is null and public.lechitas_intentos.fallos + 1 >= 5
                             then now() + interval '15 minutes' end,
      updated_at = now();
    return jsonb_build_object('error', 'credenciales');
  end if;
  delete from public.lechitas_intentos where usuario = v_user;
  return jsonb_build_object('token', private.lechitas_nueva_sesion(v_u.id, 'contraseña', p_dispositivo, p_ip));
end $function$
;

-- public.lechitas_logout(p_clave text, p_token text)
CREATE OR REPLACE FUNCTION public.lechitas_logout(p_clave text, p_token text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_sesiones where token_hash = private.lechitas_hash(p_token);
end $function$
;

-- public.lechitas_medicion_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_medicion_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_mediciones where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_medicion_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_peso_g integer, p_talla_cm numeric, p_cabeza_cm numeric, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_medicion_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_peso_g integer, p_talla_cm numeric, p_cabeza_cm numeric, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_mediciones(bebe_id, fecha, peso_g, talla_cm, cabeza_cm, nota, registrado_por)
    values (p_bebe, p_fecha, p_peso_g, p_talla_cm, p_cabeza_cm, trim(coalesce(p_nota, '')), p_usuario);
  else
    update public.lechitas_mediciones set fecha = p_fecha, peso_g = p_peso_g, talla_cm = p_talla_cm, cabeza_cm = p_cabeza_cm,
      nota = trim(coalesce(p_nota, '')) where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_mediciones_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_mediciones_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'fecha', to_char(fecha, 'YYYY-MM-DD'), 'peso_g', peso_g,
           'talla_cm', talla_cm, 'cabeza_cm', cabeza_cm, 'nota', nota) order by fecha, created_at)
         from public.lechitas_mediciones where bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer)
CREATE OR REPLACE FUNCTION public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set meta_ml = p_meta where id = p_bebe;
end $function$
;

-- public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text)
CREATE OR REPLACE FUNCTION public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  update public.lechitas_usuarios set nombre = left(trim(p_nombre), 30) where id = p_usuario and length(trim(p_nombre)) > 0;
end $function$
;

-- public.lechitas_panal_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_panal_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_panales where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamp with time zone, p_tipo text, p_consistencia text, p_color text, p_mucosidad boolean, p_quien jsonb)
CREATE OR REPLACE FUNCTION public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamp with time zone, p_tipo text, p_consistencia text DEFAULT NULL::text, p_color text DEFAULT NULL::text, p_mucosidad boolean DEFAULT false, p_quien jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'cambiado_en', cambiado_en, 'tipo', tipo, 'consistencia', consistencia,
           'color', color, 'mucosidad', mucosidad, 'registrado_por', registrado_por,
           'hecho_por', hecho_por, 'hecho_por_nombre', hecho_por_nombre) order by cambiado_en)
         from public.lechitas_panales where bebe_id = p_bebe and cambiado_en > now() - interval '60 days'), '[]'::jsonb);
end $function$
;

-- public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text)
CREATE OR REPLACE FUNCTION public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_passkeys where id = p_id and usuario_id = p_usuario;
end $function$
;

-- public.lechitas_passkey_buscar(p_clave text, p_id text)
CREATE OR REPLACE FUNCTION public.lechitas_passkey_buscar(p_clave text, p_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  return (select jsonb_build_object('id', id, 'usuario_id', usuario_id, 'public_key', public_key, 'contador', contador, 'transports', transports)
          from public.lechitas_passkeys where id = p_id);
end $function$
;

-- public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text)
CREATE OR REPLACE FUNCTION public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_passkeys(id, usuario_id, public_key, contador, transports, nombre)
  values (p_id, p_usuario, p_public_key, p_contador, coalesce(p_transports, '{}'), left(p_nombre, 60));
end $function$
;

-- public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text)
CREATE OR REPLACE FUNCTION public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_u uuid;
begin
  perform private.lechitas_check(p_clave);
  update public.lechitas_passkeys set contador = p_contador, ultimo_uso = now() where id = p_id returning usuario_id into v_u;
  if v_u is null then return null; end if;
  return private.lechitas_nueva_sesion(v_u, 'Face ID / passkey', p_dispositivo, p_ip);
end $function$
;

-- public.lechitas_passkeys_listar(p_clave text, p_usuario uuid)
CREATE OR REPLACE FUNCTION public.lechitas_passkeys_listar(p_clave text, p_usuario uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'transports', transports,
           'creada', created_at, 'ultimo_uso', ultimo_uso) order by created_at)
         from public.lechitas_passkeys where usuario_id = p_usuario), '[]'::jsonb);
end $function$
;

-- public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text)
CREATE OR REPLACE FUNCTION public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  if p_objetivo = p_usuario then return jsonb_build_object('error', 'mismo'); end if;
  if p_nueva is null or length(p_nueva) < 8 then return jsonb_build_object('error', 'corta'); end if;
  if not exists (
    select 1 from public.lechitas_miembros a
    join public.lechitas_miembros b on b.bebe_id = a.bebe_id
    where a.usuario_id = p_usuario and b.usuario_id = p_objetivo
  ) then return jsonb_build_object('error', 'sin_acceso'); end if;
  update public.lechitas_usuarios
    set password_hash = extensions.crypt(p_nueva, extensions.gen_salt('bf', 12))
    where id = p_objetivo;
  if not found then return jsonb_build_object('error', 'no_encontrado'); end if;
  delete from public.lechitas_intentos i using public.lechitas_usuarios u
    where u.id = p_objetivo and i.usuario = u.usuario;
  return jsonb_build_object('ok', true);
end $function$
;

-- public.lechitas_push_borrar(p_clave text, p_endpoint text)
CREATE OR REPLACE FUNCTION public.lechitas_push_borrar(p_clave text, p_endpoint text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_push where endpoint = p_endpoint;
end $function$
;

-- public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text)
CREATE OR REPLACE FUNCTION public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  insert into public.lechitas_push(endpoint, usuario_id, p256dh, auth, dispositivo)
  values (p_endpoint, p_usuario, p_p256dh, p_auth, left(p_dispositivo, 300))
  on conflict (endpoint) do update set usuario_id = excluded.usuario_id, p256dh = excluded.p256dh, auth = excluded.auth, dispositivo = excluded.dispositivo;
end $function$
;

-- public.lechitas_push_mias(p_clave text, p_usuario uuid)
CREATE OR REPLACE FUNCTION public.lechitas_push_mias(p_clave text, p_usuario uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  return private.lechitas_subs(array[p_usuario]);
end $function$
;

-- public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer)
CREATE OR REPLACE FUNCTION public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  update public.lechitas_bebes set resumen_hora = p_hora where id = p_bebe;
end $function$
;

-- public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date)
CREATE OR REPLACE FUNCTION public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return private.lechitas_resumen(p_bebe, p_dia);
end $function$
;

-- public.lechitas_sesion(p_clave text, p_token text)
CREATE OR REPLACE FUNCTION public.lechitas_sesion(p_clave text, p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid)
CREATE OR REPLACE FUNCTION public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  delete from public.lechitas_sesiones where id = p_sesion and usuario_id = p_usuario;
end $function$
;

-- public.lechitas_sesiones_listar(p_clave text, p_usuario uuid)
CREATE OR REPLACE FUNCTION public.lechitas_sesiones_listar(p_clave text, p_usuario uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'metodo', metodo, 'dispositivo', dispositivo, 'ip', ip,
           'creada', created_at, 'ultimo_uso', ultimo_uso) order by ultimo_uso desc)
         from public.lechitas_sesiones where usuario_id = p_usuario and expira > now()), '[]'::jsonb);
end $function$
;

-- public.lechitas_subs_otros(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_subs_otros(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return jsonb_build_object('nombre', (select nombre from public.lechitas_usuarios where id = p_usuario),
                            'bebe', (select nombre from public.lechitas_bebes where id = p_bebe),
                            'subs', private.lechitas_subs(private.lechitas_otros(p_bebe, p_usuario)));
end $function$
;

-- public.lechitas_sueno_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_sueno_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_suenos where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_quien jsonb)
CREATE OR REPLACE FUNCTION public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_quien jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone, p_quien jsonb)
CREATE OR REPLACE FUNCTION public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone, p_quien jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_sueno_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone)
CREATE OR REPLACE FUNCTION public.lechitas_sueno_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v public.lechitas_suenos;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select * into v from public.lechitas_suenos where bebe_id = p_bebe and fin is null;
  if v.id is null then return jsonb_build_object('error', 'no_durmiendo'); end if;
  if p_en <= v.inicio then return jsonb_build_object('error', 'antes_de_inicio'); end if;
  if p_en - v.inicio > interval '18 hours' then return jsonb_build_object('error', 'muy_largo'); end if;
  update public.lechitas_suenos set fin = p_en where id = v.id returning * into v;
  return jsonb_build_object('sueno', private.lechitas_sueno_json(v));
end $function$
;

-- public.lechitas_suenos_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_suenos_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(private.lechitas_sueno_json(s) order by s.inicio)
         from public.lechitas_suenos s where s.bebe_id = p_bebe and (s.fin is null or s.fin > now() - interval '45 days')), '[]'::jsonb);
end $function$
;

-- public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_suplementos where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time without time zone, p_hora_limite time without time zone, p_activo boolean)
CREATE OR REPLACE FUNCTION public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time without time zone, p_hora_limite time without time zone, p_activo boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_tomas where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamp with time zone, p_ml integer, p_aprox boolean, p_quien jsonb)
CREATE OR REPLACE FUNCTION public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamp with time zone, p_ml integer, p_aprox boolean, p_quien jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$
;

-- public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'tomada_en', tomada_en, 'ml', ml, 'aprox', aprox,
           'registrado_por', registrado_por, 'hecho_por', hecho_por, 'hecho_por_nombre', hecho_por_nombre) order by tomada_en)
         from public.lechitas_tomas where bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_touch()
CREATE OR REPLACE FUNCTION public.lechitas_touch()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$ begin new.updated_at = now(); return new; end $function$
;

-- public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
CREATE OR REPLACE FUNCTION public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  delete from public.lechitas_vacunas_extra where id = p_id and bebe_id = p_bebe;
end $function$
;

-- public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if p_id is null then
    insert into public.lechitas_vacunas_extra(bebe_id, nombre, dosis, fecha, puesta, nota, registrado_por)
    values (p_bebe, trim(p_nombre), trim(coalesce(p_dosis, '')), p_fecha, p_puesta, trim(coalesce(p_nota, '')), p_usuario);
  else
    update public.lechitas_vacunas_extra set nombre = trim(p_nombre), dosis = trim(coalesce(p_dosis, '')), fecha = p_fecha,
      puesta = p_puesta, nota = trim(coalesce(p_nota, '')) where id = p_id and bebe_id = p_bebe;
  end if;
end $function$
;

-- public.lechitas_vacuna_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_codigo text, p_fecha date, p_nota text)
CREATE OR REPLACE FUNCTION public.lechitas_vacuna_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_codigo text, p_fecha date, p_nota text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  if not exists (select 1 from private.lechitas_pni where codigo = p_codigo) then raise exception 'vacuna desconocida'; end if;
  if p_fecha is null then
    delete from public.lechitas_vacunas where bebe_id = p_bebe and codigo = p_codigo;
  else
    insert into public.lechitas_vacunas(bebe_id, codigo, puesta_en, nota, registrado_por)
    values (p_bebe, p_codigo, p_fecha, trim(coalesce(p_nota, '')), p_usuario)
    on conflict (bebe_id, codigo) do update set puesta_en = excluded.puesta_en, nota = excluded.nota;
  end if;
end $function$
;

-- public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'dosis', dosis, 'fecha', fecha,
            'puesta', puesta, 'nota', nota, 'registrado_por', registrado_por) order by fecha desc, created_at desc)
          from public.lechitas_vacunas_extra where bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- public.lechitas_vacunas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION public.lechitas_vacunas_listar(p_clave text, p_usuario uuid, p_bebe uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_nac date;
begin
  perform private.lechitas_check(p_clave);
  perform private.lechitas_miembro(p_usuario, p_bebe);
  select nacimiento into v_nac from public.lechitas_bebes where id = p_bebe;
  return coalesce((select jsonb_agg(jsonb_build_object('codigo', c.codigo, 'meses', c.meses, 'nombre', c.nombre, 'detalle', c.detalle,
           'fecha_sugerida', to_char((v_nac + make_interval(months => c.meses))::date, 'YYYY-MM-DD'),
           'puesta_en', to_char(v.puesta_en, 'YYYY-MM-DD'), 'nota', v.nota) order by c.orden)
         from private.lechitas_pni c left join public.lechitas_vacunas v on v.codigo = c.codigo and v.bebe_id = p_bebe), '[]'::jsonb);
end $function$
;

-- private.lechitas_act_json(a lechitas_actividades)
CREATE OR REPLACE FUNCTION private.lechitas_act_json(a lechitas_actividades)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object('id', a.id, 'tipo', a.tipo, 'inicio', a.inicio, 'fin', a.fin, 'nota', a.nota, 'registrado_por', a.registrado_por)
$function$
;

-- private.lechitas_autor(p_registrado uuid, p_hecho uuid, p_nombre text)
CREATE OR REPLACE FUNCTION private.lechitas_autor(p_registrado uuid, p_hecho uuid, p_nombre text)
 RETURNS uuid
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select case when p_hecho is not null then p_hecho when p_nombre is not null then null else p_registrado end
$function$
;

-- private.lechitas_avisos_examenes()
CREATE OR REPLACE FUNCTION private.lechitas_avisos_examenes()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b public.lechitas_bebes; e public.lechitas_examenes; v_ahora timestamp; v_hoy date; v_clave text; v_out jsonb := '[]'::jsonb;
begin
  for b in select * from public.lechitas_bebes loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;
    if v_ahora::time < '10:00' then continue; end if;
    for e in select * from public.lechitas_examenes where bebe_id = b.id and not realizado and fecha - v_hoy in (3, 0) loop
      v_clave := format('exam:%s:%s', e.id, v_hoy);
      if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then continue; end if;
      insert into public.lechitas_avisos_enviados(clave) values (v_clave);
      v_out := v_out || jsonb_build_object(
        'titulo', case when e.fecha = v_hoy then format('Hoy: %s 🩺', e.nombre) else format('En 3 días: %s 🩺', e.nombre) end,
        'cuerpo', format('Examen de %s.%s', b.nombre, case when e.nota <> '' then ' ' || e.nota else ' Revisen si requiere preparación.' end),
        'tag', 'exam-' || e.id, 'url', '/', 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
    end loop;
  end loop;
  return v_out;
end $function$
;

-- private.lechitas_avisos_pantalla()
CREATE OR REPLACE FUNCTION private.lechitas_avisos_pantalla()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b public.lechitas_bebes; v_min int; v_clave text; v_out jsonb := '[]'::jsonb; v_curso boolean;
begin
  for b in select * from public.lechitas_bebes where limite_pantalla > 0 loop
    v_min := private.lechitas_minutos_pantalla(b.id, b.zona_horaria);
    if v_min < b.limite_pantalla then continue; end if;
    v_clave := format('pantalla:%s:%s:%s', b.id, (now() at time zone b.zona_horaria)::date, b.limite_pantalla);
    if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then continue; end if;
    insert into public.lechitas_avisos_enviados(clave) values (v_clave);
    v_curso := exists (select 1 from public.lechitas_actividades where bebe_id = b.id and tipo = 'pantalla' and fin is null);
    v_out := v_out || jsonb_build_object(
      'titulo', '📺 Límite de pantalla',
      'cuerpo', format('%s lleva %s min de pantalla hoy (límite %s min).%s', b.nombre, v_min, b.limite_pantalla,
                       case when v_curso then ' La pantalla sigue corriendo en la app.' else '' end),
      'tag', 'pantalla', 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
  end loop;
  return v_out;
end $function$
;

-- private.lechitas_avisos_resumen()
CREATE OR REPLACE FUNCTION private.lechitas_avisos_resumen()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b public.lechitas_bebes; v_ahora timestamp; v_hoy date; v_clave text; r jsonb; v_out jsonb := '[]'::jsonb;
  v_lineas text[]; v_partes text[]; v_juegos int; m jsonb; v_total text; v_nombre_tipo text; a jsonb;
begin
  for b in select * from public.lechitas_bebes where resumen_hora is not null loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;
    if extract(hour from v_ahora) < b.resumen_hora or extract(hour from v_ahora) >= b.resumen_hora + 2 then continue; end if;
    r := private.lechitas_resumen(b.id, v_hoy);
    v_total := format('Total de %s: %s tomas · %s de %s ml · %s pañales%s', b.nombre,
      r->'tomas'->>'n', r->'tomas'->>'ml', b.meta_ml, r->'panales'->>'n',
      case when (r->'sueno'->>'min')::int > 0 then ' · ' || private.lechitas_min_txt((r->'sueno'->>'min')::int) || ' de sueño' else '' end);

    for m in select * from jsonb_array_elements(r->'miembros') loop
      v_clave := format('resumen:%s:%s:%s', b.id, v_hoy, m->>'id');
      if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then continue; end if;
      insert into public.lechitas_avisos_enviados(clave) values (v_clave);

      v_lineas := '{}';
      if (m->>'tomas')::int > 0 then
        v_lineas := v_lineas || format('🍼 Le diste %s %s (%s ml)', m->>'tomas', case when (m->>'tomas')::int = 1 then 'toma' else 'tomas' end, m->>'ml');
      end if;
      if (m->>'panales')::int > 0 then
        v_lineas := v_lineas || format('🧷 Cambiaste %s %s%s', m->>'panales', case when (m->>'panales')::int = 1 then 'pañal' else 'pañales' end,
          case when (m->>'cacas')::int > 0 then format(' (%s con caca)', m->>'cacas') else '' end);
      end if;
      if (m->>'suenos')::int > 0 then
        v_lineas := v_lineas || format('😴 La hiciste dormir %s %s', m->>'suenos', case when (m->>'suenos')::int = 1 then 'vez' else 'veces' end)
          || case when (m->>'sueno_min')::int > 0 then format(' (%s)', private.lechitas_min_txt((m->>'sueno_min')::int)) else '' end;
      end if;
      v_partes := '{}';
      for a in select * from jsonb_array_elements(m->'actividades') loop
        v_nombre_tipo := case a->>'tipo' when 'tummy' then 'tummy time' when 'gimnasio' then 'gimnasio' when 'lectura' then 'lectura'
          when 'musica' then 'música' when 'bano' then 'baño' when 'paseo' then 'paseo' when 'piel' then 'piel con piel' when 'gorjeos' then 'gorjeos' when 'estimulacion' then 'estimulación'
          when 'pantalla' then 'pantalla' else 'juegos' end;
        v_partes := v_partes || (v_nombre_tipo || ' ' || private.lechitas_min_txt((a->>'min')::int));
      end loop;
      if cardinality(v_partes) > 0 then v_lineas := v_lineas || ('🧸 ' || array_to_string(v_partes, ' · ')); end if;
      if jsonb_array_length(m->'suplementos') > 0 then
        v_lineas := v_lineas || ('💧 Le diste ' || (select string_agg(x, ', ') from jsonb_array_elements_text(m->'suplementos') x));
      end if;
      if jsonb_array_length(m->'hitos') > 0 then
        v_lineas := v_lineas || ('⭐ ' || (select string_agg(x, ', ') from jsonb_array_elements_text(m->'hitos') x));
      end if;
      if cardinality(v_lineas) = 0 then v_lineas := array['Hoy no anotaste nada.']; end if;
      v_lineas := v_lineas || v_total;

      v_out := v_out || jsonb_build_object(
        'titulo', format('Tu día con %s, %s 🌙', b.nombre, m->>'nombre'),
        'cuerpo', array_to_string(v_lineas, E'\n'), 'tag', 'resumen', 'url', '/resumen',
        'subs', private.lechitas_subs(array[(m->>'id')::uuid]));
    end loop;
  end loop;
  return v_out;
end $function$
;

-- private.lechitas_avisos_salud()
CREATE OR REPLACE FUNCTION private.lechitas_avisos_salud()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  b public.lechitas_bebes; c public.lechitas_citas; v_out jsonb := '[]'::jsonb; v_clave text; v_ahora timestamp; v_hoy date;
  m record; v_pend text;
begin
  for b in select * from public.lechitas_bebes loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;
    -- citas: el día anterior desde las 19:00 y 2 h antes
    for c in select * from public.lechitas_citas where bebe_id = b.id and fecha_hora > now() and fecha_hora < now() + interval '2 days' loop
      if (c.fecha_hora at time zone b.zona_horaria)::date = v_hoy + 1 and v_ahora::time >= '19:00' then
        v_clave := 'cita:' || c.id || ':dia';
        if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
          insert into public.lechitas_avisos_enviados(clave) values (v_clave);
          v_out := v_out || jsonb_build_object('titulo', format('Mañana: %s', c.titulo),
            'cuerpo', format('A las %s%s.', private.lechitas_hhmm(c.fecha_hora, b.zona_horaria), case when c.lugar <> '' then ' en ' || c.lugar else '' end),
            'tag', 'cita-' || c.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
        end if;
      end if;
      if c.fecha_hora - now() <= interval '2 hours' then
        v_clave := 'cita:' || c.id || ':2h';
        if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
          insert into public.lechitas_avisos_enviados(clave) values (v_clave);
          v_out := v_out || jsonb_build_object('titulo', format('Hoy a las %s: %s', private.lechitas_hhmm(c.fecha_hora, b.zona_horaria), c.titulo),
            'cuerpo', case when c.lugar <> '' then c.lugar else 'No olviden el carnet de control.' end,
            'tag', 'cita-' || c.id, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
        end if;
      end if;
    end loop;
    -- vacunas: 3 días antes y el día que corresponde, a partir de las 10:00, si falta alguna de esa edad
    if b.nacimiento is not null and v_ahora::time >= '10:00' then
      for m in select distinct meses from private.lechitas_pni where meses > 0 loop
        if (b.nacimiento + make_interval(months => m.meses))::date - v_hoy in (3, 0) then
          select string_agg(p.nombre, ', ' order by p.orden) into v_pend from private.lechitas_pni p
          where p.meses = m.meses and not exists (select 1 from public.lechitas_vacunas v where v.bebe_id = b.id and v.codigo = p.codigo);
          if v_pend is not null then
            v_clave := format('vac:%s:%s:%s', b.id, m.meses, v_hoy);
            if not exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then
              insert into public.lechitas_avisos_enviados(clave) values (v_clave);
              v_out := v_out || jsonb_build_object(
                'titulo', case when (b.nacimiento + make_interval(months => m.meses))::date = v_hoy
                               then format('Hoy %s cumple %s meses 💉', b.nombre, m.meses)
                               else format('En 3 días tocan las vacunas de los %s meses', m.meses) end,
                'cuerpo', format('Pendientes: %s. Recuerden llevar el carnet.', v_pend),
                'tag', 'vac-' || m.meses, 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
            end if;
          end if;
        end if;
      end loop;
    end if;
  end loop;
  return v_out;
end $function$
;

-- private.lechitas_avisos_vacunas_extra()
CREATE OR REPLACE FUNCTION private.lechitas_avisos_vacunas_extra()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b public.lechitas_bebes; v public.lechitas_vacunas_extra; v_ahora timestamp; v_hoy date; v_clave text; v_out jsonb := '[]'::jsonb;
begin
  for b in select * from public.lechitas_bebes loop
    v_ahora := now() at time zone b.zona_horaria;
    v_hoy := v_ahora::date;
    if v_ahora::time < '10:00' then continue; end if;
    for v in select * from public.lechitas_vacunas_extra where bebe_id = b.id and not puesta and fecha - v_hoy in (3, 0) loop
      v_clave := format('vacx:%s:%s', v.id, v_hoy);
      if exists (select 1 from public.lechitas_avisos_enviados where clave = v_clave) then continue; end if;
      insert into public.lechitas_avisos_enviados(clave) values (v_clave);
      v_out := v_out || jsonb_build_object(
        'titulo', case when v.fecha = v_hoy then format('Hoy toca: %s 💉', v.nombre) else format('En 3 días: %s 💉', v.nombre) end,
        'cuerpo', format('Vacuna complementaria de %s%s. Recuerden llevar el carnet.', b.nombre,
                         case when v.dosis <> '' then ' (' || v.dosis || ')' else '' end),
        'tag', 'vacx-' || v.id, 'url', '/', 'subs', private.lechitas_subs(private.lechitas_todos(b.id)));
    end loop;
  end loop;
  return v_out;
end $function$
;

-- private.lechitas_check(p_clave text)
CREATE OR REPLACE FUNCTION private.lechitas_check(p_clave text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_clave is null or encode(extensions.digest(p_clave, 'sha256'), 'hex')
     <> (select clave_hash from private.lechitas_config) then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
end $function$
;

-- private.lechitas_hash(p text)
CREATE OR REPLACE FUNCTION private.lechitas_hash(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$ select encode(extensions.digest(p, 'sha256'), 'hex') $function$
;

-- private.lechitas_hhmm(t timestamp with time zone, tz text)
CREATE OR REPLACE FUNCTION private.lechitas_hhmm(t timestamp with time zone, tz text)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$ select regexp_replace(to_char(t at time zone tz, 'HH24:MI'), '^0(\d)', '\1') $function$
;

-- private.lechitas_miembro(p_usuario uuid, p_bebe uuid)
CREATE OR REPLACE FUNCTION private.lechitas_miembro(p_usuario uuid, p_bebe uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not exists (select 1 from public.lechitas_miembros where usuario_id = p_usuario and bebe_id = p_bebe) then
    raise exception 'sin acceso' using errcode = '42501';
  end if;
end $function$
;

-- private.lechitas_min_txt(p integer)
CREATE OR REPLACE FUNCTION private.lechitas_min_txt(p integer)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$ select case when p < 60 then p || ' min' when p % 60 = 0 then (p / 60) || ' h' else (p / 60) || ' h ' || (p % 60) || ' min' end $function$
;

-- private.lechitas_minutos_pantalla(p_bebe uuid, p_tz text)
CREATE OR REPLACE FUNCTION private.lechitas_minutos_pantalla(p_bebe uuid, p_tz text)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(round(sum(extract(epoch from (
           least(coalesce(a.fin, now()), d.hasta) - greatest(a.inicio, d.desde))) / 60))::int, 0)
  from (select ((now() at time zone p_tz)::date::timestamp at time zone p_tz) as desde,
               (((now() at time zone p_tz)::date + 1)::timestamp at time zone p_tz) as hasta) d
  join public.lechitas_actividades a on a.bebe_id = p_bebe and a.tipo = 'pantalla'
   and a.inicio < d.hasta and coalesce(a.fin, now()) > d.desde;
$function$
;

-- private.lechitas_nueva_sesion(p_usuario uuid, p_metodo text, p_dispositivo text, p_ip text)
CREATE OR REPLACE FUNCTION private.lechitas_nueva_sesion(p_usuario uuid, p_metodo text, p_dispositivo text, p_ip text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_token text := encode(extensions.gen_random_bytes(32), 'hex');
begin
  insert into public.lechitas_sesiones(usuario_id, token_hash, metodo, dispositivo, ip, expira)
  values (p_usuario, private.lechitas_hash(v_token), p_metodo, left(p_dispositivo, 300), left(p_ip, 64), now() + interval '90 days');
  delete from public.lechitas_sesiones where expira < now();
  return v_token;
end $function$
;

-- private.lechitas_otros(p_bebe uuid, p_usuario uuid)
CREATE OR REPLACE FUNCTION private.lechitas_otros(p_bebe uuid, p_usuario uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(array_agg(usuario_id), '{}') from public.lechitas_miembros where bebe_id = p_bebe and usuario_id <> p_usuario
$function$
;

-- private.lechitas_quien(p_bebe uuid, p_quien jsonb, OUT hecho_por uuid, OUT hecho_por_nombre text)
CREATE OR REPLACE FUNCTION private.lechitas_quien(p_bebe uuid, p_quien jsonb, OUT hecho_por uuid, OUT hecho_por_nombre text)
 RETURNS record
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
end $function$
;

-- private.lechitas_resumen(p_bebe uuid, p_dia date)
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
end $function$
;

-- private.lechitas_subs(p_usuarios uuid[])
CREATE OR REPLACE FUNCTION private.lechitas_subs(p_usuarios uuid[])
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object('endpoint', endpoint, 'p256dh', p256dh, 'auth', auth)), '[]'::jsonb)
  from public.lechitas_push where usuario_id = any(p_usuarios)
$function$
;

-- private.lechitas_sueno_json(s lechitas_suenos)
CREATE OR REPLACE FUNCTION private.lechitas_sueno_json(s lechitas_suenos)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object('id', s.id, 'inicio', s.inicio, 'fin', s.fin, 'registrado_por', s.registrado_por,
    'hecho_por', s.hecho_por, 'hecho_por_nombre', s.hecho_por_nombre)
$function$
;

-- private.lechitas_todos(p_bebe uuid)
CREATE OR REPLACE FUNCTION private.lechitas_todos(p_bebe uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(array_agg(usuario_id), '{}') from public.lechitas_miembros where bebe_id = p_bebe
$function$
;

-- private.lechitas_turno_suplemento(p_aviso time without time zone, p_ahora time without time zone)
CREATE OR REPLACE FUNCTION private.lechitas_turno_suplemento(p_aviso time without time zone, p_ahora time without time zone)
 RETURNS time without time zone
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  with recursive t(h) as (
    select p_aviso
    union all
    select (h + case when h >= time '23:00' then interval '15 min'
                     when h >= time '22:00' then interval '30 min'
                     else interval '1 hour' end)::time
    from t
    where h < time '23:45'
      and (h + case when h >= time '23:00' then interval '15 min'
                    when h >= time '22:00' then interval '30 min'
                    else interval '1 hour' end)::time > h
  )
  select max(h) from t where h <= p_ahora and h <= time '23:45'
$function$
;

-- 8. Triggers
CREATE TRIGGER lechitas_tomas_touch BEFORE UPDATE ON public.lechitas_tomas FOR EACH ROW EXECUTE FUNCTION lechitas_touch();

-- 9. Permisos de ejecución de las funciones (tal como están en Supabase)
revoke all on function public.lechitas_actividad_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_actividad_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_actividad_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_actividad_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tipo text, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_nota text) from public;
grant execute on function public.lechitas_actividad_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tipo text, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_nota text) to anon;
grant execute on function public.lechitas_actividad_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tipo text, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_nota text) to service_role;
revoke all on function public.lechitas_actividad_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text, p_en timestamp with time zone) from public;
grant execute on function public.lechitas_actividad_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text, p_en timestamp with time zone) to anon;
grant execute on function public.lechitas_actividad_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text, p_en timestamp with time zone) to service_role;
revoke all on function public.lechitas_actividad_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) from public;
grant execute on function public.lechitas_actividad_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) to anon;
grant execute on function public.lechitas_actividad_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) to service_role;
revoke all on function public.lechitas_actividades_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_actividades_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_actividades_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text) from public;
grant execute on function public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text) to anon;
grant execute on function public.lechitas_alta_completar(p_clave text, p_token text, p_usuario text, p_password text, p_dispositivo text, p_ip text) to service_role;
revoke all on function public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer) from public;
grant execute on function public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer) to anon;
grant execute on function public.lechitas_alta_crear(p_clave text, p_nombre text, p_dias integer) to service_role;
revoke all on function public.lechitas_alta_info(p_clave text, p_token text) from public;
grant execute on function public.lechitas_alta_info(p_clave text, p_token text) to anon;
grant execute on function public.lechitas_alta_info(p_clave text, p_token text) to service_role;
revoke all on function public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric) from public;
grant execute on function public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric) to anon;
grant execute on function public.lechitas_aviso_horas(p_clave text, p_usuario uuid, p_bebe uuid, p_horas numeric) to service_role;
revoke all on function public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid) from public;
grant execute on function public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid) to anon;
grant execute on function public.lechitas_aviso_toma(p_clave text, p_usuario uuid, p_bebe uuid, p_toma uuid) to service_role;
revoke all on function public.lechitas_aviso_turno(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text) from public;
grant execute on function public.lechitas_aviso_turno(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text) to anon;
grant execute on function public.lechitas_aviso_turno(p_clave text, p_usuario uuid, p_bebe uuid, p_tipo text) to service_role;
revoke all on function public.lechitas_aviso_turno_config(p_clave text, p_usuario uuid, p_bebe uuid, p_n integer) from public;
grant execute on function public.lechitas_aviso_turno_config(p_clave text, p_usuario uuid, p_bebe uuid, p_n integer) to anon;
grant execute on function public.lechitas_aviso_turno_config(p_clave text, p_usuario uuid, p_bebe uuid, p_n integer) to service_role;
revoke all on function public.lechitas_avisos_pendientes(p_clave text) from public;
grant execute on function public.lechitas_avisos_pendientes(p_clave text) to anon;
grant execute on function public.lechitas_avisos_pendientes(p_clave text) to service_role;
revoke all on function public.lechitas_bebe(p_clave text, p_usuario uuid) from public;
grant execute on function public.lechitas_bebe(p_clave text, p_usuario uuid) to anon;
grant execute on function public.lechitas_bebe(p_clave text, p_usuario uuid) to service_role;
revoke all on function public.lechitas_bolso_accion(p_clave text, p_usuario uuid, p_bebe uuid, p_accion text, p_id uuid, p_texto text) from public;
grant execute on function public.lechitas_bolso_accion(p_clave text, p_usuario uuid, p_bebe uuid, p_accion text, p_id uuid, p_texto text) to anon;
grant execute on function public.lechitas_bolso_accion(p_clave text, p_usuario uuid, p_bebe uuid, p_accion text, p_id uuid, p_texto text) to service_role;
revoke all on function public.lechitas_bolso_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_bolso_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_bolso_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid) from public;
grant execute on function public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid) to anon;
grant execute on function public.lechitas_cambiar_password(p_clave text, p_usuario uuid, p_actual text, p_nueva text, p_sesion uuid) to service_role;
revoke all on function public.lechitas_cita_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_cita_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_cita_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_cita_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha_hora timestamp with time zone, p_titulo text, p_lugar text, p_nota text) from public;
grant execute on function public.lechitas_cita_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha_hora timestamp with time zone, p_titulo text, p_lugar text, p_nota text) to anon;
grant execute on function public.lechitas_cita_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha_hora timestamp with time zone, p_titulo text, p_lugar text, p_nota text) to service_role;
revoke all on function public.lechitas_citas_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_citas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_citas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text) from public;
grant execute on function public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text) to anon;
grant execute on function public.lechitas_desafio_consumir(p_clave text, p_id uuid, p_tipo text) to service_role;
revoke all on function public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid) from public;
grant execute on function public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid) to anon;
grant execute on function public.lechitas_desafio_crear(p_clave text, p_tipo text, p_challenge text, p_usuario uuid) to service_role;
revoke all on function public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to authenticated;
grant execute on function public.lechitas_diario_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text) from public;
grant execute on function public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text) to anon;
grant execute on function public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text) to authenticated;
grant execute on function public.lechitas_diario_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_hora time without time zone, p_etiquetas text[], p_que_paso text, p_que_funciono text) to service_role;
revoke all on function public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid) to authenticated;
grant execute on function public.lechitas_diario_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) from public;
grant execute on function public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) to anon;
grant execute on function public.lechitas_dosis_deshacer(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) to service_role;
revoke all on function public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) from public;
grant execute on function public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) to anon;
grant execute on function public.lechitas_dosis_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_suplemento uuid) to service_role;
revoke all on function public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to authenticated;
grant execute on function public.lechitas_examen_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text) from public;
grant execute on function public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text) to anon;
grant execute on function public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text) to authenticated;
grant execute on function public.lechitas_examen_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_fecha date, p_realizado boolean, p_resultado text, p_nota text) to service_role;
revoke all on function public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid) to authenticated;
grant execute on function public.lechitas_examenes_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_hito_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_hito_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_hito_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_hito_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_titulo text, p_nota text) from public;
grant execute on function public.lechitas_hito_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_titulo text, p_nota text) to anon;
grant execute on function public.lechitas_hito_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_titulo text, p_nota text) to service_role;
revoke all on function public.lechitas_hitos_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_hitos_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_hitos_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer) from public;
grant execute on function public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer) to anon;
grant execute on function public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer) to authenticated;
grant execute on function public.lechitas_limite_pantalla_config(p_clave text, p_usuario uuid, p_bebe uuid, p_min integer) to service_role;
revoke all on function public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text) from public;
grant execute on function public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text) to anon;
grant execute on function public.lechitas_login(p_clave text, p_usuario text, p_password text, p_dispositivo text, p_ip text) to service_role;
revoke all on function public.lechitas_logout(p_clave text, p_token text) from public;
grant execute on function public.lechitas_logout(p_clave text, p_token text) to anon;
grant execute on function public.lechitas_logout(p_clave text, p_token text) to service_role;
revoke all on function public.lechitas_medicion_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_medicion_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_medicion_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_medicion_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_peso_g integer, p_talla_cm numeric, p_cabeza_cm numeric, p_nota text) from public;
grant execute on function public.lechitas_medicion_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_peso_g integer, p_talla_cm numeric, p_cabeza_cm numeric, p_nota text) to anon;
grant execute on function public.lechitas_medicion_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_fecha date, p_peso_g integer, p_talla_cm numeric, p_cabeza_cm numeric, p_nota text) to service_role;
revoke all on function public.lechitas_mediciones_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_mediciones_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_mediciones_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer) from public;
grant execute on function public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer) to anon;
grant execute on function public.lechitas_meta(p_clave text, p_usuario uuid, p_bebe uuid, p_meta integer) to service_role;
revoke all on function public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text) from public;
grant execute on function public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text) to anon;
grant execute on function public.lechitas_nombre(p_clave text, p_usuario uuid, p_nombre text) to service_role;
revoke all on function public.lechitas_panal_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_panal_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_panal_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamp with time zone, p_tipo text, p_consistencia text, p_color text, p_mucosidad boolean, p_quien jsonb) from public;
grant execute on function public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamp with time zone, p_tipo text, p_consistencia text, p_color text, p_mucosidad boolean, p_quien jsonb) to anon;
grant execute on function public.lechitas_panal_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_en timestamp with time zone, p_tipo text, p_consistencia text, p_color text, p_mucosidad boolean, p_quien jsonb) to service_role;
revoke all on function public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_panales_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text) from public;
grant execute on function public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text) to anon;
grant execute on function public.lechitas_passkey_borrar(p_clave text, p_usuario uuid, p_id text) to service_role;
revoke all on function public.lechitas_passkey_buscar(p_clave text, p_id text) from public;
grant execute on function public.lechitas_passkey_buscar(p_clave text, p_id text) to anon;
grant execute on function public.lechitas_passkey_buscar(p_clave text, p_id text) to service_role;
revoke all on function public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text) from public;
grant execute on function public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text) to anon;
grant execute on function public.lechitas_passkey_guardar(p_clave text, p_usuario uuid, p_id text, p_public_key text, p_contador bigint, p_transports text[], p_nombre text) to service_role;
revoke all on function public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text) from public;
grant execute on function public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text) to anon;
grant execute on function public.lechitas_passkey_login(p_clave text, p_id text, p_contador bigint, p_dispositivo text, p_ip text) to service_role;
revoke all on function public.lechitas_passkeys_listar(p_clave text, p_usuario uuid) from public;
grant execute on function public.lechitas_passkeys_listar(p_clave text, p_usuario uuid) to anon;
grant execute on function public.lechitas_passkeys_listar(p_clave text, p_usuario uuid) to service_role;
revoke all on function public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text) from public;
grant execute on function public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text) to anon;
grant execute on function public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text) to authenticated;
grant execute on function public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text) to service_role;
revoke all on function public.lechitas_push_borrar(p_clave text, p_endpoint text) from public;
grant execute on function public.lechitas_push_borrar(p_clave text, p_endpoint text) to anon;
grant execute on function public.lechitas_push_borrar(p_clave text, p_endpoint text) to service_role;
revoke all on function public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text) from public;
grant execute on function public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text) to anon;
grant execute on function public.lechitas_push_guardar(p_clave text, p_usuario uuid, p_endpoint text, p_p256dh text, p_auth text, p_dispositivo text) to service_role;
revoke all on function public.lechitas_push_mias(p_clave text, p_usuario uuid) from public;
grant execute on function public.lechitas_push_mias(p_clave text, p_usuario uuid) to anon;
grant execute on function public.lechitas_push_mias(p_clave text, p_usuario uuid) to service_role;
revoke all on function public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer) from public;
grant execute on function public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer) to anon;
grant execute on function public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer) to authenticated;
grant execute on function public.lechitas_resumen_config(p_clave text, p_usuario uuid, p_bebe uuid, p_hora integer) to service_role;
revoke all on function public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date) from public;
grant execute on function public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date) to anon;
grant execute on function public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date) to authenticated;
grant execute on function public.lechitas_resumen_dia(p_clave text, p_usuario uuid, p_bebe uuid, p_dia date) to service_role;
revoke all on function public.lechitas_sesion(p_clave text, p_token text) from public;
grant execute on function public.lechitas_sesion(p_clave text, p_token text) to anon;
grant execute on function public.lechitas_sesion(p_clave text, p_token text) to service_role;
revoke all on function public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid) from public;
grant execute on function public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid) to anon;
grant execute on function public.lechitas_sesion_cerrar(p_clave text, p_usuario uuid, p_sesion uuid) to service_role;
revoke all on function public.lechitas_sesiones_listar(p_clave text, p_usuario uuid) from public;
grant execute on function public.lechitas_sesiones_listar(p_clave text, p_usuario uuid) to anon;
grant execute on function public.lechitas_sesiones_listar(p_clave text, p_usuario uuid) to service_role;
revoke all on function public.lechitas_subs_otros(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_subs_otros(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_subs_otros(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_sueno_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_sueno_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_sueno_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_quien jsonb) from public;
grant execute on function public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_quien jsonb) to anon;
grant execute on function public.lechitas_sueno_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_inicio timestamp with time zone, p_fin timestamp with time zone, p_quien jsonb) to service_role;
revoke all on function public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone, p_quien jsonb) from public;
grant execute on function public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone, p_quien jsonb) to anon;
grant execute on function public.lechitas_sueno_iniciar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone, p_quien jsonb) to service_role;
revoke all on function public.lechitas_sueno_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) from public;
grant execute on function public.lechitas_sueno_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) to anon;
grant execute on function public.lechitas_sueno_terminar(p_clave text, p_usuario uuid, p_bebe uuid, p_en timestamp with time zone) to service_role;
revoke all on function public.lechitas_suenos_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_suenos_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_suenos_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_suplemento_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time without time zone, p_hora_limite time without time zone, p_activo boolean) from public;
grant execute on function public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time without time zone, p_hora_limite time without time zone, p_activo boolean) to anon;
grant execute on function public.lechitas_suplemento_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_hora_aviso time without time zone, p_hora_limite time without time zone, p_activo boolean) to service_role;
revoke all on function public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_suplementos_hoy(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_toma_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamp with time zone, p_ml integer, p_aprox boolean, p_quien jsonb) from public;
grant execute on function public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamp with time zone, p_ml integer, p_aprox boolean, p_quien jsonb) to anon;
grant execute on function public.lechitas_toma_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_tomada_en timestamp with time zone, p_ml integer, p_aprox boolean, p_quien jsonb) to service_role;
revoke all on function public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_tomas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_touch() from public;
grant execute on function public.lechitas_touch() to anon;
grant execute on function public.lechitas_touch() to authenticated;
grant execute on function public.lechitas_touch() to service_role;
revoke all on function public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) from public;
grant execute on function public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to anon;
grant execute on function public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to authenticated;
grant execute on function public.lechitas_vacuna_extra_borrar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid) to service_role;
revoke all on function public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text) from public;
grant execute on function public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text) to anon;
grant execute on function public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text) to authenticated;
grant execute on function public.lechitas_vacuna_extra_guardar(p_clave text, p_usuario uuid, p_bebe uuid, p_id uuid, p_nombre text, p_dosis text, p_fecha date, p_puesta boolean, p_nota text) to service_role;
revoke all on function public.lechitas_vacuna_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_codigo text, p_fecha date, p_nota text) from public;
grant execute on function public.lechitas_vacuna_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_codigo text, p_fecha date, p_nota text) to anon;
grant execute on function public.lechitas_vacuna_marcar(p_clave text, p_usuario uuid, p_bebe uuid, p_codigo text, p_fecha date, p_nota text) to service_role;
revoke all on function public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid) to authenticated;
grant execute on function public.lechitas_vacunas_extra_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function public.lechitas_vacunas_listar(p_clave text, p_usuario uuid, p_bebe uuid) from public;
grant execute on function public.lechitas_vacunas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to anon;
grant execute on function public.lechitas_vacunas_listar(p_clave text, p_usuario uuid, p_bebe uuid) to service_role;
revoke all on function private.lechitas_act_json(a lechitas_actividades) from public;
revoke all on function private.lechitas_autor(p_registrado uuid, p_hecho uuid, p_nombre text) from public;
revoke all on function private.lechitas_avisos_examenes() from public;
revoke all on function private.lechitas_avisos_pantalla() from public;
revoke all on function private.lechitas_avisos_resumen() from public;
revoke all on function private.lechitas_avisos_salud() from public;
revoke all on function private.lechitas_avisos_vacunas_extra() from public;
revoke all on function private.lechitas_check(p_clave text) from public;
revoke all on function private.lechitas_hash(p text) from public;
revoke all on function private.lechitas_hhmm(t timestamp with time zone, tz text) from public;
revoke all on function private.lechitas_miembro(p_usuario uuid, p_bebe uuid) from public;
revoke all on function private.lechitas_minutos_pantalla(p_bebe uuid, p_tz text) from public;
revoke all on function private.lechitas_nueva_sesion(p_usuario uuid, p_metodo text, p_dispositivo text, p_ip text) from public;
revoke all on function private.lechitas_otros(p_bebe uuid, p_usuario uuid) from public;
revoke all on function private.lechitas_quien(p_bebe uuid, p_quien jsonb, OUT hecho_por uuid, OUT hecho_por_nombre text) from public;
revoke all on function private.lechitas_resumen(p_bebe uuid, p_dia date) from public;
revoke all on function private.lechitas_subs(p_usuarios uuid[]) from public;
revoke all on function private.lechitas_sueno_json(s lechitas_suenos) from public;
revoke all on function private.lechitas_todos(p_bebe uuid) from public;
revoke all on function private.lechitas_turno_suplemento(p_aviso time without time zone, p_ahora time without time zone) from public;

-- 10. Aviso cada 5 minutos (pg_cron + pg_net). Reemplaza <CRON_SECRET> por el valor de CRON_SECRET en Vercel.
-- select cron.schedule('michi-avisos', '*/5 * * * *', $$
--   select net.http_post(
--     url := 'https://lechitas.vercel.app/api/cron/avisos',
--     headers := jsonb_build_object('content-type', 'application/json', 'x-cron-secret', '<CRON_SECRET>'),
--     body := '{}'::jsonb,
--     timeout_milliseconds := 20000
--   )
-- $$);
-- Sin pg_cron: usar el Cron de Vercel u otro programador que haga POST a /api/cron/avisos con el header x-cron-secret.
