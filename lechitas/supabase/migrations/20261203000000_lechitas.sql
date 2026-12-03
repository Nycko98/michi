-- Lechitas: tablas con prefijo lechitas_ dentro del proyecto Supabase compartido "proyectos".
create schema if not exists private;
grant usage on schema private to authenticated;

create table public.lechitas_bebes (
  id uuid primary key default gen_random_uuid(),
  nombre text not null,
  nacimiento date,
  meta_ml integer not null default 600 check (meta_ml > 0 and meta_ml <= 3000),
  zona_horaria text not null default 'America/Santiago',
  created_at timestamptz not null default now()
);

create table public.lechitas_cuidadores (
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nombre text,
  created_at timestamptz not null default now(),
  primary key (bebe_id, user_id)
);
create index on public.lechitas_cuidadores(user_id);

create table public.lechitas_invitaciones (
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  email text not null,
  created_at timestamptz not null default now(),
  primary key (bebe_id, email),
  check (email = lower(email))
);

create table public.lechitas_tomas (
  id uuid primary key default gen_random_uuid(),
  bebe_id uuid not null references public.lechitas_bebes(id) on delete cascade,
  tomada_en timestamptz not null,
  ml integer not null check (ml > 0 and ml <= 1000),
  aprox boolean not null default false,
  registrado_por uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.lechitas_tomas(bebe_id, tomada_en);
create index on public.lechitas_tomas(registrado_por);
alter table public.lechitas_tomas replica identity full;

create or replace function private.lechitas_es_cuidador(p_bebe uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists(select 1 from public.lechitas_cuidadores c where c.bebe_id = p_bebe and c.user_id = (select auth.uid())) $$;
revoke execute on function private.lechitas_es_cuidador(uuid) from public, anon;
grant execute on function private.lechitas_es_cuidador(uuid) to authenticated;

-- Al iniciar sesión, convierte las invitaciones del correo en membresías.
create or replace function public.lechitas_aceptar_invitaciones()
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_email text := lower((select auth.jwt()->>'email')); n integer;
begin
  if (select auth.uid()) is null or v_email is null then return 0; end if;
  insert into public.lechitas_cuidadores(bebe_id, user_id)
    select i.bebe_id, (select auth.uid()) from public.lechitas_invitaciones i where i.email = v_email
    on conflict do nothing;
  get diagnostics n = row_count;
  delete from public.lechitas_invitaciones where email = v_email;
  return n;
end $$;
revoke execute on function public.lechitas_aceptar_invitaciones() from public, anon;
grant execute on function public.lechitas_aceptar_invitaciones() to authenticated;

create or replace function public.lechitas_touch() returns trigger language plpgsql set search_path = ''
as $$ begin new.updated_at = now(); return new; end $$;
create trigger lechitas_tomas_touch before update on public.lechitas_tomas for each row execute function public.lechitas_touch();

alter table public.lechitas_bebes enable row level security;
alter table public.lechitas_cuidadores enable row level security;
alter table public.lechitas_invitaciones enable row level security;
alter table public.lechitas_tomas enable row level security;

create policy "ver bebe" on public.lechitas_bebes for select to authenticated using ((select private.lechitas_es_cuidador(id)));
create policy "editar bebe" on public.lechitas_bebes for update to authenticated using ((select private.lechitas_es_cuidador(id))) with check ((select private.lechitas_es_cuidador(id)));
create policy "ver cuidadores" on public.lechitas_cuidadores for select to authenticated using ((select private.lechitas_es_cuidador(bebe_id)));
create policy "editar mi nombre" on public.lechitas_cuidadores for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "ver invitaciones" on public.lechitas_invitaciones for select to authenticated using ((select private.lechitas_es_cuidador(bebe_id)));
create policy "invitar" on public.lechitas_invitaciones for insert to authenticated with check ((select private.lechitas_es_cuidador(bebe_id)));
create policy "borrar invitacion" on public.lechitas_invitaciones for delete to authenticated using ((select private.lechitas_es_cuidador(bebe_id)));
create policy "ver tomas" on public.lechitas_tomas for select to authenticated using ((select private.lechitas_es_cuidador(bebe_id)));
create policy "anotar tomas" on public.lechitas_tomas for insert to authenticated with check ((select private.lechitas_es_cuidador(bebe_id)));
create policy "editar tomas" on public.lechitas_tomas for update to authenticated using ((select private.lechitas_es_cuidador(bebe_id))) with check ((select private.lechitas_es_cuidador(bebe_id)));
create policy "borrar tomas" on public.lechitas_tomas for delete to authenticated using ((select private.lechitas_es_cuidador(bebe_id)));

alter publication supabase_realtime add table public.lechitas_tomas;
