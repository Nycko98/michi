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
  const { bebeId, metaMl, avisoHoras, avisoTurno, limitePantalla, resumenHora } = await req.json().catch(() => ({}));
  if (typeof bebeId !== "string") return error("Falta el bebé.");
  if (metaMl !== undefined) {
    if (!Number.isInteger(metaMl) || metaMl <= 0 || metaMl > 3000) return error("Meta entre 1 y 3000 ml.");
    await rpc("lechitas_meta", { p_usuario: s.usuario_id, p_bebe: bebeId, p_meta: metaMl });
  }
  if (avisoHoras !== undefined) {
    if (typeof avisoHoras !== "number" || avisoHoras < 0 || avisoHoras > 12) return error("Aviso entre 0 y 12 horas.");
    await rpc("lechitas_aviso_horas", { p_usuario: s.usuario_id, p_bebe: bebeId, p_horas: Math.round(avisoHoras * 2) / 2 });
  }
  if (avisoTurno !== undefined) {
    if (!Number.isInteger(avisoTurno) || avisoTurno < 0 || avisoTurno > 20) return error("Diferencia entre 0 y 20.");
    await rpc("lechitas_aviso_turno_config", { p_usuario: s.usuario_id, p_bebe: bebeId, p_n: avisoTurno });
  }
  if (resumenHora !== undefined) {
    if (resumenHora !== null && (!Number.isInteger(resumenHora) || resumenHora < 0 || resumenHora > 23)) return error("Hora inválida.");
    await rpc("lechitas_resumen_config", { p_usuario: s.usuario_id, p_bebe: bebeId, p_hora: resumenHora });
  }
  if (limitePantalla !== undefined) {
    if (!Number.isInteger(limitePantalla) || limitePantalla < 0 || limitePantalla > 600) return error("Límite entre 0 y 600 minutos.");
    await rpc("lechitas_limite_pantalla_config", { p_usuario: s.usuario_id, p_bebe: bebeId, p_min: limitePantalla });
  }
  return json({ ok: true });
});
