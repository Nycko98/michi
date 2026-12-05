import { rpc } from "@/server/db";
import { dispositivo, guardarToken } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const POST = manejar(async (req: Request) => {
  const { usuario, password, cliente } = await req.json().catch(() => ({}));
  if (typeof usuario !== "string" || typeof password !== "string" || !usuario || !password) return error("Ingresa usuario y contraseña.");
  const r = await rpc<{ token?: string; error?: string; hasta?: string }>("lechitas_login", {
    p_usuario: usuario,
    p_password: password,
    ...(await dispositivo()),
  });
  if (r.error === "bloqueado") return error("Demasiados intentos fallidos. Espera 15 minutos.", 429);
  if (!r.token) return error("Usuario o contraseña incorrectos.", 401);
  // La app nativa guarda el token en el Keychain/Keystore y lo manda como Bearer.
  if (cliente === "nativo") return json({ ok: true, token: r.token });
  await guardarToken(r.token);
  return json({ ok: true });
});
