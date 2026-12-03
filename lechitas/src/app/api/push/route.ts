import { rpc } from "@/server/db";
import { dispositivo, exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

// Guarda la suscripción push de este dispositivo.
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const sub = await req.json().catch(() => null);
  const endpoint = sub?.endpoint;
  const p256dh = sub?.keys?.p256dh;
  const auth = sub?.keys?.auth;
  if (typeof endpoint !== "string" || !endpoint.startsWith("https://") || typeof p256dh !== "string" || typeof auth !== "string")
    return error("Suscripción inválida.");
  const d = await dispositivo();
  await rpc("lechitas_push_guardar", {
    p_usuario: s.usuario_id,
    p_endpoint: endpoint,
    p_p256dh: p256dh,
    p_auth: auth,
    p_dispositivo: d.p_dispositivo,
  });
  return json({ ok: true });
});

export const DELETE = manejar(async (req: Request) => {
  await exigirSesion();
  const endpoint = new URL(req.url).searchParams.get("endpoint");
  if (!endpoint) return error("Falta el endpoint.");
  await rpc("lechitas_push_borrar", { p_endpoint: endpoint });
  return json({ ok: true });
});
