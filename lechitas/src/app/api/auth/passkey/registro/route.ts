import { generateRegistrationOptions, verifyRegistrationResponse } from "@simplewebauthn/server";
import { isoBase64URL } from "@simplewebauthn/server/helpers";
import { rpc } from "@/server/db";
import { dispositivo, exigirSesion, guardarDesafio, tomarDesafio } from "@/server/sesion";
import { rp } from "@/server/webauthn";
import { error, json, manejar } from "@/server/http";

type Passkey = { id: string; transports: string[] };

// GET: opciones para crear una passkey (Face ID / huella) en este dispositivo.
export const GET = manejar(async () => {
  const s = await exigirSesion();
  const { rpID, rpName } = await rp();
  const existentes = await rpc<Passkey[]>("lechitas_passkeys_listar", { p_usuario: s.usuario_id });
  const opciones = await generateRegistrationOptions({
    rpName,
    rpID,
    userName: s.usuario,
    userDisplayName: s.nombre,
    userID: isoBase64URL.toBuffer(s.webauthn_id, "base64"),
    attestationType: "none",
    excludeCredentials: existentes.map((p) => ({ id: p.id, transports: p.transports })),
    authenticatorSelection: { residentKey: "required", userVerification: "preferred" },
  });
  const id = await rpc<string>("lechitas_desafio_crear", { p_tipo: "registro", p_challenge: opciones.challenge, p_usuario: s.usuario_id });
  await guardarDesafio(id);
  return json(opciones);
});

// POST: verifica la respuesta del dispositivo y guarda la passkey.
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const desafioId = await tomarDesafio();
  const d = desafioId
    ? await rpc<{ challenge: string; usuario_id: string } | null>("lechitas_desafio_consumir", { p_id: desafioId, p_tipo: "registro" })
    : null;
  if (!d || d.usuario_id !== s.usuario_id) return error("El intento expiró. Vuelve a intentar.");
  const { rpID, origin } = await rp();
  const v = await verifyRegistrationResponse({
    response: await req.json(),
    expectedChallenge: d.challenge,
    expectedOrigin: origin,
    expectedRPID: rpID,
  }).catch(() => null);
  if (!v?.verified) return error("No se pudo verificar la passkey.");
  const c = v.registrationInfo.credential;
  await rpc("lechitas_passkey_guardar", {
    p_usuario: s.usuario_id,
    p_id: c.id,
    p_public_key: isoBase64URL.fromBuffer(c.publicKey),
    p_contador: c.counter,
    p_transports: c.transports ?? [],
    p_nombre: (await dispositivo()).p_dispositivo,
  });
  return json({ ok: true });
});
