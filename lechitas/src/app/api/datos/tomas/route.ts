import { after } from "next/server";
import { rpc } from "@/server/db";
import { enviar, type Aviso } from "@/server/push";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { quienDe } from "@/server/validar";

const UUID = /^[0-9a-f-]{36}$/i;

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = new URL(req.url).searchParams.get("bebe") ?? "";
  if (!UUID.test(bebe)) return error("Falta el bebé.");
  return json(await rpc("lechitas_tomas_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

// Crea o edita (si viene id de una toma existente).
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  const fecha = new Date(b.tomadaEn);
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  if (Number.isNaN(fecha.getTime())) return error("Hora inválida.");
  if (!Number.isInteger(b.ml) || b.ml <= 0 || b.ml > 1000) return error("Cantidad entre 1 y 1000 ml.");
  const quien = quienDe(b.quien);
  if (quien === false) return error("Revisa quién lo hizo (máximo 30 letras).");
  const fila = await rpc("lechitas_toma_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_tomada_en: fecha.toISOString(),
    p_ml: b.ml,
    p_aprox: !!b.aprox,
    p_quien: quien,
  });
  if (b.nueva === true) {
    after(async () => {
      const aviso = await rpc<Aviso | null>("lechitas_aviso_toma", {
        p_usuario: s.usuario_id,
        p_bebe: b.bebeId,
        p_toma: (fila as { id: string }).id,
      });
      await enviar(aviso);
      await enviar(await rpc<Aviso | null>("lechitas_aviso_turno", { p_usuario: s.usuario_id, p_bebe: b.bebeId, p_tipo: "toma" }));
    });
  }
  return json(fila);
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  if (!UUID.test(bebe) || !UUID.test(id)) return error("Datos inválidos.");
  await rpc("lechitas_toma_borrar", { p_usuario: s.usuario_id, p_bebe: bebe, p_id: id });
  return json({ ok: true });
});
