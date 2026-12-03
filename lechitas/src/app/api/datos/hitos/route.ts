import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

const UUID = /^[0-9a-f-]{36}$/i;
const FECHA = /^\d{4}-\d{2}-\d{2}$/;

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = new URL(req.url).searchParams.get("bebe") ?? "";
  if (!UUID.test(bebe)) return error("Falta el bebé.");
  return json(await rpc("lechitas_hitos_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  if (typeof b.titulo !== "string" || !b.titulo.trim() || b.titulo.length > 80) return error("Escribe el hito (máx. 80 caracteres).");
  if (!FECHA.test(b.fecha ?? "")) return error("Fecha inválida.");
  await rpc("lechitas_hito_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_fecha: b.fecha,
    p_titulo: b.titulo,
    p_nota: typeof b.nota === "string" ? b.nota.slice(0, 1000) : "",
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  if (!UUID.test(bebe) || !UUID.test(id)) return error("Datos inválidos.");
  await rpc("lechitas_hito_borrar", { p_usuario: s.usuario_id, p_bebe: bebe, p_id: id });
  return json({ ok: true });
});
