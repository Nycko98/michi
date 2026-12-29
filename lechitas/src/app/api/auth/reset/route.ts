import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { UUID } from "@/server/validar";

// Un miembro de la familia le fija una nueva contraseña a otro (p. ej. si la olvidó).
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const { objetivoId, nueva } = await req.json().catch(() => ({}));
  if (!UUID.test(objetivoId ?? "")) return error("Falta el miembro.");
  if (typeof nueva !== "string" || nueva.length < 8) return error("La nueva contraseña debe tener al menos 8 caracteres.");
  const r = await rpc<{ ok?: boolean; error?: string }>("lechitas_password_reset", {
    p_usuario: s.usuario_id,
    p_objetivo: objetivoId,
    p_nueva: nueva,
  });
  if (r.error === "mismo") return error("Para tu propia contraseña usa “Cambiar contraseña”.");
  if (r.error === "sin_acceso") return error("Esa persona no es de tu familia.", 403);
  if (r.error === "no_encontrado") return error("No se encontró a esa persona.", 404);
  if (r.error === "corta") return error("La nueva contraseña debe tener al menos 8 caracteres.");
  return json({ ok: true });
});
