import { rpc } from "@/server/db";
import { borrarToken, tokenActual } from "@/server/sesion";
import { json, manejar } from "@/server/http";

export const POST = manejar(async () => {
  const token = await tokenActual();
  if (token) await rpc("lechitas_logout", { p_token: token });
  await borrarToken();
  return json({ ok: true });
});
