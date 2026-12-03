import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, FECHA, numeroOpc, texto, UUID } from "@/server/validar";

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_mediciones_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id)) || !FECHA.test(b.fecha ?? "")) return error("Datos inválidos.");
  const peso = numeroOpc(b.pesoG, 500, 30000);
  const talla = numeroOpc(b.tallaCm, 30, 130);
  const cabeza = numeroOpc(b.cabezaCm, 20, 60);
  if ([peso, talla, cabeza].some((x) => Number.isNaN(x))) return error("Revisa los valores: peso en gramos, talla y cabeza en cm.");
  if (peso === null && talla === null && cabeza === null) return error("Ingresa al menos el peso, la talla o la cabeza.");
  await rpc("lechitas_medicion_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_fecha: b.fecha,
    p_peso_g: peso === null ? null : Math.round(peso),
    p_talla_cm: talla,
    p_cabeza_cm: cabeza,
    p_nota: texto(b.nota, 500),
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_medicion_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
