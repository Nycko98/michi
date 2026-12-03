import { rpc } from "@/server/db";
import { dispositivo, guardarToken } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

export const GET = manejar(async (req: Request) => {
  const t = new URL(req.url).searchParams.get("t") ?? "";
  const info = t ? await rpc<{ nombre: string; bebe: string } | null>("lechitas_alta_info", { p_token: t }) : null;
  return info ? json(info) : error("Este link no es válido o ya se usó.", 404);
});

const ERRORES: Record<string, string> = {
  link: "Este link no es válido o ya se usó.",
  usuario_formato: "El usuario debe tener 3 a 30 caracteres: letras minúsculas, números, punto, guion o guion bajo.",
  corta: "La contraseña debe tener al menos 8 caracteres.",
  usuario_tomado: "Ese usuario ya existe. Elige otro.",
};

export const POST = manejar(async (req: Request) => {
  const { token, usuario, password } = await req.json().catch(() => ({}));
  if (![token, usuario, password].every((x) => typeof x === "string")) return error("Datos incompletos.");
  const r = await rpc<{ token?: string; error?: string }>("lechitas_alta_completar", {
    p_token: token,
    p_usuario: usuario,
    p_password: password,
    ...(await dispositivo()),
  });
  if (!r.token) return error(ERRORES[r.error ?? ""] ?? "No se pudo crear la cuenta.");
  await guardarToken(r.token);
  return json({ ok: true });
});
