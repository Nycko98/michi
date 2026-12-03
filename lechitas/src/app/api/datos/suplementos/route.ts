import { after } from "next/server";
import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { enviar, type Aviso } from "@/server/push";
import { error, json, manejar } from "@/server/http";

const UUID = /^[0-9a-f-]{36}$/i;
const HORA = /^([01]\d|2[0-3]):[0-5]\d$/;

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = new URL(req.url).searchParams.get("bebe") ?? "";
  if (!UUID.test(bebe)) return error("Falta el bebé.");
  return json(await rpc("lechitas_suplementos_hoy", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

// Dar o deshacer la dosis de hoy.
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || !UUID.test(b.id ?? "")) return error("Datos inválidos.");
  const args = { p_usuario: s.usuario_id, p_bebe: b.bebeId, p_suplemento: b.id };
  if (b.accion === "deshacer") {
    await rpc("lechitas_dosis_deshacer", args);
    return json({ ok: true });
  }
  const r = await rpc<{ ok?: boolean; error?: string; por?: string; hora?: string; aviso?: Aviso }>("lechitas_dosis_marcar", args);
  if (r.error === "ya_dado") return error(`Ya se lo dio ${r.por ?? "alguien"} a las ${r.hora}.`, 409);
  if (r.aviso) after(() => enviar(r.aviso!));
  return json({ ok: true });
});

// Crear o editar un suplemento.
export const PUT = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  if (typeof b.nombre !== "string" || !b.nombre.trim() || b.nombre.length > 40) return error("Escribe el nombre.");
  if (!HORA.test(b.horaAviso ?? "") || !HORA.test(b.horaLimite ?? "")) return error("Horas inválidas.");
  if (b.horaLimite <= b.horaAviso) return error("La hora del segundo aviso debe ser después del primero.");
  await rpc("lechitas_suplemento_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_nombre: b.nombre,
    p_dosis: typeof b.dosis === "string" ? b.dosis.slice(0, 60) : "",
    p_hora_aviso: b.horaAviso,
    p_hora_limite: b.horaLimite,
    p_activo: b.activo !== false,
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  if (!UUID.test(bebe) || !UUID.test(id)) return error("Datos inválidos.");
  await rpc("lechitas_suplemento_borrar", { p_usuario: s.usuario_id, p_bebe: bebe, p_id: id });
  return json({ ok: true });
});
