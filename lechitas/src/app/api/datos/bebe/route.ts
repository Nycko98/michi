import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

type BebeFila = { id: string } | null;

export const GET = manejar(async () => {
  const s = await exigirSesion();
  return json(await rpc<BebeFila>("lechitas_bebe", { p_usuario: s.usuario_id }));
});

export const PATCH = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const { bebeId, metaMl } = await req.json().catch(() => ({}));
  if (typeof bebeId !== "string" || !Number.isInteger(metaMl) || metaMl <= 0 || metaMl > 3000) return error("Meta entre 1 y 3000 ml.");
  await rpc("lechitas_meta", { p_usuario: s.usuario_id, p_bebe: bebeId, p_meta: metaMl });
  return json({ ok: true });
});
