import { generateAuthenticationOptions, verifyAuthenticationResponse, type AuthenticationResponseJSON } from "@simplewebauthn/server";
import { isoBase64URL } from "@simplewebauthn/server/helpers";
import { rpc } from "@/server/db";
import { dispositivo, guardarDesafio, guardarToken, tomarDesafio } from "@/server/sesion";
import { rp } from "@/server/webauthn";
import { error, json, manejar } from "@/server/http";

// GET: desafío para entrar con Face ID. Sin usuario: el teléfono ofrece la passkey guardada.
export const GET = manejar(async () => {
  const { rpID } = await rp();
  const opciones = await generateAuthenticationOptions({ rpID, userVerification: "preferred" });
  const id = await rpc<string>("lechitas_desafio_crear", { p_tipo: "login", p_challenge: opciones.challenge, p_usuario: null });
  await guardarDesafio(id);
  return json(opciones);
});

export const POST = manejar(async (req: Request) => {
  const respuesta = (await req.json()) as AuthenticationResponseJSON;
  const desafioId = await tomarDesafio();
  const d = desafioId ? await rpc<{ challenge: string } | null>("lechitas_desafio_consumir", { p_id: desafioId, p_tipo: "login" }) : null;
  if (!d) return error("El intento expiró. Vuelve a intentar.");
  const pk = await rpc<{ id: string; public_key: string; contador: number; transports: string[] } | null>("lechitas_passkey_buscar", {
    p_id: respuesta.id,
  });
  if (!pk) return error("Esta passkey ya no está registrada. Entra con tu contraseña.", 401);
  const { rpID, origin } = await rp();
  const v = await verifyAuthenticationResponse({
    response: respuesta,
    expectedChallenge: d.challenge,
    expectedOrigin: origin,
    expectedRPID: rpID,
    credential: { id: pk.id, publicKey: isoBase64URL.toBuffer(pk.public_key), counter: Number(pk.contador), transports: pk.transports },
  }).catch(() => null);
  if (!v?.verified) return error("No se pudo verificar tu identidad.", 401);
  const token = await rpc<string | null>("lechitas_passkey_login", {
    p_id: pk.id,
    p_contador: v.authenticationInfo.newCounter,
    ...(await dispositivo()),
  });
  if (!token) return error("No se pudo iniciar sesión.", 401);
  await guardarToken(token);
  return json({ ok: true });
});
