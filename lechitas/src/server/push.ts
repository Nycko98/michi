import "server-only";
import { createECDH, hkdfSync } from "node:crypto";
import * as webpush from "web-push";
import { rpc } from "./db";

const b64url = (b: Buffer) => b.toString("base64url");

/**
 * Claves VAPID derivadas de LECHITAS_SERVER_KEY: son estables y no hay otro secreto que guardar.
 * (32 bytes aleatorios de HKDF son una clave privada P-256 válida con probabilidad ~1 - 2⁻³².)
 */
export function clavesVapid() {
  const clave = process.env.LECHITAS_SERVER_KEY;
  if (!clave) return null;
  const priv = Buffer.from(hkdfSync("sha256", clave, "michi", "vapid-p256", 32));
  const ecdh = createECDH("prime256v1");
  ecdh.setPrivateKey(priv);
  return { publicKey: b64url(ecdh.getPublicKey()), privateKey: b64url(priv) };
}

export type Sub = { endpoint: string; p256dh: string; auth: string };
export type Aviso = { titulo: string; cuerpo: string; tag?: string; url?: string; subs: Sub[] };

let listo = false;
function configurar() {
  if (listo) return true;
  const k = clavesVapid();
  if (!k) return false;
  webpush.setVapidDetails("mailto:niicolito08@gmail.com", k.publicKey, k.privateKey);
  listo = true;
  return true;
}

/** Envía el aviso a cada suscripción. Borra las que el navegador ya dio de baja. */
export async function enviar(aviso: Aviso | null) {
  if (!aviso?.subs?.length || !configurar()) return 0;
  const payload = JSON.stringify({ titulo: aviso.titulo, cuerpo: aviso.cuerpo, tag: aviso.tag, url: aviso.url ?? "/" });
  let enviados = 0;
  await Promise.all(
    aviso.subs.map(async (s) => {
      try {
        await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, {
          TTL: 60 * 60,
          urgency: "high",
        });
        enviados++;
      } catch (e) {
        const code = (e as { statusCode?: number }).statusCode;
        if (code === 404 || code === 410) await rpc("lechitas_push_borrar", { p_endpoint: s.endpoint }).catch(() => {});
        else console.error("push", code, (e as Error).message);
      }
    }),
  );
  return enviados;
}
