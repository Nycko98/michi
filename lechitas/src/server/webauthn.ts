import "server-only";
import { headers } from "next/headers";

/** rpID y origen esperados. En producción vienen del entorno; en local, del host. */
export async function rp() {
  const rpID = process.env.WEBAUTHN_RP_ID;
  const origin = process.env.WEBAUTHN_ORIGIN;
  if (rpID && origin) return { rpID, origin, rpName: "Lechitas" };
  const host = (await headers()).get("host") ?? "localhost:3000";
  return { rpID: host.split(":")[0], origin: `http://${host}`, rpName: "Lechitas" };
}
