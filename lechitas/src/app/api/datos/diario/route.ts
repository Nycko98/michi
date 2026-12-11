import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, FECHA, texto, UUID } from "@/server/validar";

const HORA = /^([01]\d|2[0-3]):[0-5]\d$/;
const ETIQUETAS = ["llanto", "colicos", "gases", "sueno", "alimentacion", "piel", "fiebre", "animo", "otro"];

// Diario: qué pasó un día y qué funcionó.
export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_diario_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  if (!FECHA.test(b.fecha ?? "")) return error("Fecha inválida.");
  if (b.hora && !HORA.test(b.hora)) return error("Hora inválida.");
  if (typeof b.quePaso !== "string" || !b.quePaso.trim()) return error("Cuenta qué pasó.");
  const etiquetas = Array.isArray(b.etiquetas) ? b.etiquetas.filter((e: unknown) => ETIQUETAS.includes(e as string)).slice(0, 6) : [];
  await rpc("lechitas_diario_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_fecha: b.fecha,
    p_hora: b.hora || null,
    p_etiquetas: etiquetas,
    p_que_paso: texto(b.quePaso, 1500),
    p_que_funciono: texto(b.queFunciono, 1500),
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_diario_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
