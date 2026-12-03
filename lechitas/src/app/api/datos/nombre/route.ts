import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const { nombre } = await req.json().catch(() => ({}));
  if (typeof nombre !== "string" || !nombre.trim()) return error("Escribe tu nombre.");
  await rpc("lechitas_nombre", { p_usuario: s.usuario_id, p_nombre: nombre });
  return json({ ok: true });
});
