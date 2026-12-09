import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, texto, UUID } from "@/server/validar";

const TIPOS = ["tummy", "gimnasio", "lectura", "musica", "bano", "paseo", "piel", "gorjeos", "estimulacion", "pantalla", "otro"];
const ERRORES: Record<string, string> = {
  en_curso: "Ya hay una actividad en curso. Termínala primero.",
  sin_curso: "No hay una actividad en curso.",
  antes_de_inicio: "La hora de término debe ser después del inicio.",
  muy_largo: "Una actividad no puede durar más de 6 horas.",
  no_encontrada: "No se encontró esa actividad.",
};

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_actividades_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  const fecha = (v: unknown) => (typeof v === "string" && !Number.isNaN(new Date(v).getTime()) ? new Date(v).toISOString() : null);
  const base = { p_usuario: s.usuario_id, p_bebe: b.bebeId };
  let r: { error?: string; actividad?: unknown };
  if (b.accion === "iniciar") {
    const en = fecha(b.en);
    if (!en || !TIPOS.includes(b.tipo)) return error("Datos inválidos.");
    r = await rpc("lechitas_actividad_iniciar", { ...base, p_tipo: b.tipo, p_en: en });
  } else if (b.accion === "terminar") {
    const en = fecha(b.en);
    if (!en) return error("Hora inválida.");
    r = await rpc("lechitas_actividad_terminar", { ...base, p_en: en });
  } else if (b.accion === "guardar") {
    const inicio = fecha(b.inicio);
    const fin = b.fin === null ? null : fecha(b.fin);
    if (!inicio || (b.fin !== null && !fin) || !TIPOS.includes(b.tipo)) return error("Datos inválidos.");
    r = await rpc("lechitas_actividad_guardar", {
      ...base,
      p_id: b.id ?? null,
      p_tipo: b.tipo,
      p_inicio: inicio,
      p_fin: fin,
      p_nota: texto(b.nota, 300),
    });
  } else return error("Acción inválida.");
  if (r.error) return error(ERRORES[r.error] ?? "No se pudo guardar.", 409);
  return json(r.actividad);
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_actividad_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
