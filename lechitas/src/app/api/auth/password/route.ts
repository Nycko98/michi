import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const { actual, nueva } = await req.json().catch(() => ({}));
  if (typeof actual !== "string" || typeof nueva !== "string") return error("Datos incompletos.");
  const r = await rpc<{ ok?: boolean; error?: string }>("lechitas_cambiar_password", {
    p_usuario: s.usuario_id,
    p_actual: actual,
    p_nueva: nueva,
    p_sesion: s.sesion_id,
  });
  if (r.error === "credenciales") return error("La contraseña actual no es correcta.", 401);
  if (r.error === "corta") return error("La nueva contraseña debe tener al menos 8 caracteres.");
  return json({ ok: true });
});
