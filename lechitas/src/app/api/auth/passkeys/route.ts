import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const GET = manejar(async () => {
  const s = await exigirSesion();
  return json(await rpc("lechitas_passkeys_listar", { p_usuario: s.usuario_id }));
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const id = new URL(req.url).searchParams.get("id");
  if (!id) return error("Falta la passkey.");
  await rpc("lechitas_passkey_borrar", { p_usuario: s.usuario_id, p_id: id });
  return json({ ok: true });
});
