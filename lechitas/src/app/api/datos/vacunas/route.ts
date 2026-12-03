import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, FECHA, texto, UUID } from "@/server/validar";

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_vacunas_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

// Marca (con fecha) o desmarca (fecha null) una o varias vacunas.
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  const codigos: unknown[] = Array.isArray(b.codigos) ? b.codigos : [];
  if (!UUID.test(b.bebeId ?? "") || !codigos.length || codigos.some((c) => typeof c !== "string" || !/^[a-z0-9-]{2,20}$/.test(c)))
    return error("Datos inválidos.");
  if (b.fecha !== null && !FECHA.test(b.fecha ?? "")) return error("Fecha inválida.");
  for (const c of codigos)
    await rpc("lechitas_vacuna_marcar", {
      p_usuario: s.usuario_id,
      p_bebe: b.bebeId,
      p_codigo: c,
      p_fecha: b.fecha,
      p_nota: texto(b.nota, 300),
    });
  return json({ ok: true });
});
