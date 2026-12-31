-- Varios bebés: listar todos los bebés del usuario (hoy lechitas_bebe trae solo el primero)
-- y crear uno nuevo vinculándolo al usuario. Sin cambios de tablas.

create or replace function public.lechitas_bebes(p_clave text, p_usuario uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  return coalesce((select jsonb_agg(jsonb_build_object(
            'id', b.id, 'nombre', b.nombre, 'nacimiento', b.nacimiento, 'meta_ml', b.meta_ml, 'zona_horaria', b.zona_horaria,
            'aviso_tomas_horas', b.aviso_tomas_horas, 'aviso_turno', b.aviso_turno, 'limite_pantalla', b.limite_pantalla,
            'resumen_hora', b.resumen_hora,
            'miembros', (select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre)) from public.lechitas_miembros m2
                          join public.lechitas_usuarios u on u.id = m2.usuario_id where m2.bebe_id = b.id))
            order by b.created_at)
          from public.lechitas_bebes b join public.lechitas_miembros m on m.bebe_id = b.id
          where m.usuario_id = p_usuario), '[]'::jsonb);
end $$;

create or replace function public.lechitas_crear_bebe(p_clave text, p_usuario uuid, p_nombre text, p_nacimiento date, p_zona text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_nombre text := nullif(btrim(p_nombre), '');
begin
  perform private.lechitas_check(p_clave);
  if v_nombre is null then return jsonb_build_object('error', 'nombre'); end if;
  insert into public.lechitas_bebes(nombre, nacimiento, zona_horaria)
    values (left(v_nombre, 60), p_nacimiento, coalesce(nullif(btrim(p_zona), ''), 'America/Santiago'))
    returning id into v_id;
  insert into public.lechitas_miembros(bebe_id, usuario_id) values (v_id, p_usuario);
  return (select jsonb_build_object('id', b.id, 'nombre', b.nombre, 'nacimiento', b.nacimiento, 'meta_ml', b.meta_ml, 'zona_horaria', b.zona_horaria,
            'aviso_tomas_horas', b.aviso_tomas_horas, 'aviso_turno', b.aviso_turno, 'limite_pantalla', b.limite_pantalla,
            'resumen_hora', b.resumen_hora,
            'miembros', (select jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.nombre)) from public.lechitas_miembros m2
                          join public.lechitas_usuarios u on u.id = m2.usuario_id where m2.bebe_id = b.id))
          from public.lechitas_bebes b where b.id = v_id);
end $$;

revoke execute on function public.lechitas_bebes(text,uuid) from public, authenticated;
grant execute on function public.lechitas_bebes(text,uuid) to anon;
revoke execute on function public.lechitas_crear_bebe(text,uuid,text,date,text) from public, authenticated;
grant execute on function public.lechitas_crear_bebe(text,uuid,text,date,text) to anon;
