-- Aviso del suplemento: a su hora, después cada 1 hora si nadie lo marca,
-- cada 30 min desde las 22:00 y cada 15 min desde las 23:00 (último a las 23:45).
-- Aplicada en Supabase el 29 dic 2026. lechitas_avisos_pendientes cambia solo en el bloque de suplementos.
create or replace function private.lechitas_turno_suplemento(p_aviso time, p_ahora time)
returns time language sql immutable set search_path to '' as $$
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
$$;
revoke all on function private.lechitas_turno_suplemento(time, time) from public, anon, authenticated;

-- Bloque nuevo dentro del loop de suplementos de public.lechitas_avisos_pendientes:
--   turno = private.lechitas_turno_suplemento(hora_aviso, ahora); solo si empezó hace <= 14 min;
--   clave 'sup:<id>:<dia>:<HHMI>'; textos: "Hora del X 💧" (primer turno),
--   "¿Ya le dieron el X?" (antes de las 22:00), "Falta el X de hoy ⏰" (desde las 22:00).
-- La definición completa está en la base (pg_get_functiondef).
