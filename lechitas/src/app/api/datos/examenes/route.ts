import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, FECHA, texto, UUID } from "@/server/validar";

// Exámenes médicos: realizados (con resultado) o programados.
export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_examenes_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  if (typeof b.nombre !== "string" || !b.nombre.trim() || b.nombre.length > 80) return error("Escribe el examen (máx. 80 caracteres).");
  if (!FECHA.test(b.fecha ?? "")) return error("Fecha inválida.");
  await rpc("lechitas_examen_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_nombre: b.nombre,
    p_fecha: b.fecha,
    p_realizado: b.realizado !== false,
    p_resultado: texto(b.resultado, 1000),
    p_nota: texto(b.nota, 300),
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_examen_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
