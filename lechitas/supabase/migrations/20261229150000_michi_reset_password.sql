-- Michi: restablecer la contraseña de un miembro de la familia.
-- Para cuando alguien (p. ej. la pareja) olvidó su contraseña: otro miembro de la misma familia
-- le fija una nueva. Como todo acá, solo el servidor de Next puede llamarla (exige la clave del servidor),
-- y quien pide y el objetivo tienen que compartir una bebé. No toca las sesiones ya abiertas del objetivo:
-- si estaba con sesión en su teléfono, sigue; si estaba bloqueado afuera, ahora entra con la nueva.
create or replace function public.lechitas_password_reset(p_clave text, p_usuario uuid, p_objetivo uuid, p_nueva text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.lechitas_check(p_clave);
  if p_objetivo = p_usuario then return jsonb_build_object('error', 'mismo'); end if;
  if p_nueva is null or length(p_nueva) < 8 then return jsonb_build_object('error', 'corta'); end if;
  -- Quien pide y el objetivo deben ser miembros de una misma bebé.
  if not exists (
    select 1 from public.lechitas_miembros a
    join public.lechitas_miembros b on b.bebe_id = a.bebe_id
    where a.usuario_id = p_usuario and b.usuario_id = p_objetivo
  ) then return jsonb_build_object('error', 'sin_acceso'); end if;
  update public.lechitas_usuarios
    set password_hash = extensions.crypt(p_nueva, extensions.gen_salt('bf', 12))
    where id = p_objetivo;
  if not found then return jsonb_build_object('error', 'no_encontrado'); end if;
  -- Por si estaba bloqueado por intentos fallidos, se destraba.
  delete from public.lechitas_intentos i using public.lechitas_usuarios u
    where u.id = p_objetivo and i.usuario = u.usuario;
  return jsonb_build_object('ok', true);
end $$;
