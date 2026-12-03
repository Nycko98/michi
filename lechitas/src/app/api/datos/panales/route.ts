import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

const UUID = /^[0-9a-f-]{36}$/i;
const TIPOS = ["pipi", "caca", "ambos"];

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = new URL(req.url).searchParams.get("bebe") ?? "";
  if (!UUID.test(bebe)) return error("Falta el bebé.");
  return json(await rpc("lechitas_panales_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  const fecha = new Date(b.cambiadoEn);
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id)) || !TIPOS.includes(b.tipo) || Number.isNaN(fecha.getTime()))
    return error("Datos inválidos.");
  return json(
    await rpc("lechitas_panal_guardar", {
      p_usuario: s.usuario_id,
      p_bebe: b.bebeId,
      p_id: b.id ?? null,
      p_en: fecha.toISOString(),
      p_tipo: b.tipo,
    }),
  );
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  if (!UUID.test(bebe) || !UUID.test(id)) return error("Datos inválidos.");
  await rpc("lechitas_panal_borrar", { p_usuario: s.usuario_id, p_bebe: bebe, p_id: id });
  return json({ ok: true });
});
