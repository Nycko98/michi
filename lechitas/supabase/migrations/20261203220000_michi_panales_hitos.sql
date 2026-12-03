-- Michi: pañales e hitos (solo texto).

create table public.lechitas_panales (
  id uuid primary key default gen_random_uuid(),
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  cambiado_en timestamptz not null,
  tipo text not null check (tipo in ('pipi', 'caca', 'ambos')),
  registrado_por uuid references public.lechitas_usuarios(id) on delete set null,
  created_at timestamptz not null default now()
);
create index on public.lechitas_panales(bebe_id, cambiado_en);
create index on public.lechitas_panales(registrado_por);

create table public.lechitas_hitos (
  id uuid primary key default gen_random_uuid(),
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  fecha date not null,
  titulo text not null check (length(titulo) between 1 and 80),
  nota text not null default '' check (length(nota) <= 1000),
  registrado_por uuid references public.lechitas_usuarios(id) on delete set null,
  created_at timestamptz not null default now()
);
create index on public.lechitas_hitos(bebe_id, fecha);
create index on public.lechitas_hitos(registrado_por);

alter table public.lechitas_panales enable row level security;
alter table public.lechitas_hitos enable row level security;

insert into public.lechitas_hitos(bebe_id, fecha, titulo)
select id, '2026-12-01', 'Primera carcajada' from public.lechitas_bebes where nombre = 'Michi';

-- Funciones: lechitas_panales_listar (últimos 60 días), lechitas_panal_guardar (upsert),
-- lechitas_panal_borrar, lechitas_hitos_listar, lechitas_hito_guardar, lechitas_hito_borrar.
-- Todas exigen la clave del servidor y ser miembro del bebé (ver migración aplicada en Supabase
-- "michi_panales_hitos" para el cuerpo completo).
