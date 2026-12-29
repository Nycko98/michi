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
end $function$;
