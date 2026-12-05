import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

const UUID = /^[0-9a-f-]{36}$/i;
const FECHA = /^\d{4}-\d{2}-\d{2}$/;

// Resumen de un día: totales y lo que anotó cada uno.
export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const dia = q.get("dia") ?? "";
  if (!UUID.test(bebe) || !FECHA.test(dia)) return error("Datos inválidos.");
  return json(await rpc("lechitas_resumen_dia", { p_usuario: s.usuario_id, p_bebe: bebe, p_dia: dia }));
});
