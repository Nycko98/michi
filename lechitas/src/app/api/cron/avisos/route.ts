import { timingSafeEqual } from "node:crypto";
import { rpc } from "@/server/db";
import { enviar, type Aviso } from "@/server/push";
import { error, json, manejar } from "@/server/http";

function autorizado(req: Request) {
  const esperado = process.env.CRON_SECRET ?? "";
  const dado = req.headers.get("x-cron-secret") ?? "";
  return esperado.length > 0 && dado.length === esperado.length && timingSafeEqual(Buffer.from(dado), Buffer.from(esperado));
}

// Lo llama pg_cron (Supabase) cada 5 minutos.
export const POST = manejar(async (req: Request) => {
  if (!autorizado(req)) return error("No autorizado", 401);
  const avisos = await rpc<Aviso[]>("lechitas_avisos_pendientes");
  const enviados = (await Promise.all(avisos.map(enviar))).reduce((a, b) => a + b, 0);
  return json({ avisos: avisos.length, enviados });
});
