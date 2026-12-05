import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, texto, UUID } from "@/server/validar";

const ACCIONES = ["marcar", "desmarcar", "agregar", "renombrar", "borrar", "reiniciar"];

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_bolso_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || !ACCIONES.includes(b.accion)) return error("Datos inválidos.");
  const necesitaId = !["agregar", "reiniciar"].includes(b.accion);
  if (necesitaId && !UUID.test(b.id ?? "")) return error("Falta el ítem.");
  const t = texto(b.texto, 60).trim();
  if ((b.accion === "agregar" || b.accion === "renombrar") && !t) return error("Escribe el nombre del ítem.");
  await rpc("lechitas_bolso_accion", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_accion: b.accion,
    p_id: necesitaId ? b.id : null,
    p_texto: t,
  });
  return json({ ok: true });
});
