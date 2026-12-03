import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { enviar, type Sub } from "@/server/push";
import { error, json, manejar } from "@/server/http";

export const POST = manejar(async () => {
  const s = await exigirSesion();
  const subs = await rpc<Sub[]>("lechitas_push_mias", { p_usuario: s.usuario_id });
  const n = await enviar({ titulo: "Michi 💗", cuerpo: "¡Las notificaciones funcionan en este dispositivo!", tag: "prueba", subs });
  return n ? json({ enviados: n }) : error("No se pudo enviar. Activa las notificaciones de nuevo.");
});
