import { rpc } from "@/server/db";
import { sesionActual } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const GET = manejar(async () => {
  const s = await sesionActual();
  if (!s) return error("Sin sesión", 401);
  const passkeys = await rpc<unknown[]>("lechitas_passkeys_listar", { p_usuario: s.usuario_id });
  return json({ id: s.usuario_id, usuario: s.usuario, nombre: s.nombre, sesionId: s.sesion_id, tienePasskey: passkeys.length > 0 });
});
