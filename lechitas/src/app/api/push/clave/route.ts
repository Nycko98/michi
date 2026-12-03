import { connection } from "next/server";
import { clavesVapid } from "@/server/push";
import { error, json, manejar } from "@/server/http";

// Clave pública VAPID para suscribirse a las notificaciones.
export const GET = manejar(async () => {
  await connection(); // se calcula en cada request, no en el build
  const k = clavesVapid();
  return k ? json({ clave: k.publicKey }) : error("Notificaciones no configuradas.", 503);
});
