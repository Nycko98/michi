import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const GET = manejar(async () => {
  const s = await exigirSesion();
  const lista = await rpc<{ id: string }[]>("lechitas_sesiones_listar", { p_usuario: s.usuario_id });
  return json(lista.map((x) => ({ ...x, actual: x.id === s.sesion_id })));
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const id = new URL(req.url).searchParams.get("id");
  if (!id) return error("Falta la sesión.");
  await rpc("lechitas_sesion_cerrar", { p_usuario: s.usuario_id, p_sesion: id });
  return json({ ok: true });
});
