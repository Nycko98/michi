import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, texto, UUID } from "@/server/validar";

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_citas_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  const cuando = new Date(b.fechaHora);
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id)) || Number.isNaN(cuando.getTime())) return error("Datos inválidos.");
  if (typeof b.titulo !== "string" || !b.titulo.trim()) return error("Escribe qué control o cita es.");
  await rpc("lechitas_cita_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_fecha_hora: cuando.toISOString(),
    p_titulo: texto(b.titulo, 80),
    p_lugar: texto(b.lugar, 120),
    p_nota: texto(b.nota, 500),
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_cita_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
