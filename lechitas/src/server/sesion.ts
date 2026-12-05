import "server-only";
import { cookies, headers } from "next/headers";
import { rpc } from "./db";

export const COOKIE = "lechitas_sesion";
const COOKIE_DESAFIO = "lechitas_desafio";
const NOVENTA_DIAS = 60 * 60 * 24 * 90;

export type Sesion = { usuario_id: string; sesion_id: string; usuario: string; nombre: string; webauthn_id: string };

const seguro = () => process.env.NODE_ENV === "production";

export async function guardarToken(token: string) {
  (await cookies()).set(COOKIE, token, { httpOnly: true, secure: seguro(), sameSite: "lax", path: "/", maxAge: NOVENTA_DIAS });
}

export async function borrarToken() {
  (await cookies()).delete(COOKIE);
}

/** Token de la app nativa: `Authorization: Bearer <token>`. */
async function tokenBearer() {
  const h = (await headers()).get("authorization") ?? "";
  const m = /^Bearer ([A-Za-z0-9_\-.~+/=]{20,200})$/.exec(h);
  return m ? m[1] : null;
}

export async function tokenActual() {
  return (await tokenBearer()) ?? (await cookies()).get(COOKIE)?.value ?? null;
}

export async function sesionActual(): Promise<Sesion | null> {
  const bearer = await tokenBearer();
  const token = bearer ?? (await cookies()).get(COOKIE)?.value ?? null;
  if (!token) return null;
  const s = await rpc<Sesion | null>("lechitas_sesion", { p_token: token });
  if (s && !bearer) await guardarToken(token); // renueva la cookie: la sesión dura mientras se use
  return s;
}

export class NoAutenticado extends Error {}

export async function exigirSesion(): Promise<Sesion> {
  const s = await sesionActual();
  if (!s) throw new NoAutenticado();
  return s;
}

/** Dispositivo legible a partir del user-agent, para la lista de sesiones. */
export async function dispositivo() {
  const h = await headers();
  const ua = h.get("user-agent") ?? "";
  const app = /MichiApp-iOS/.test(ua) ? "App iPhone" : /MichiApp-Android/.test(ua) ? "App Android" : null;
  const ip = (h.get("x-forwarded-for") ?? "").split(",")[0].trim() || null;
  if (app) return { p_dispositivo: app, p_ip: ip };
  const so = /iPhone/.test(ua)
    ? "iPhone"
    : /iPad/.test(ua)
      ? "iPad"
      : /Android/.test(ua)
        ? "Android"
        : /Mac OS X/.test(ua)
          ? "Mac"
          : /Windows/.test(ua)
            ? "Windows"
            : "Otro";
  const nav =
    /CriOS|Chrome/.test(ua) && !/Edg/.test(ua)
      ? "Chrome"
      : /Edg/.test(ua)
        ? "Edge"
        : /Firefox|FxiOS/.test(ua)
          ? "Firefox"
          : /Safari/.test(ua)
            ? "Safari"
            : "";
  return { p_dispositivo: [so, nav].filter(Boolean).join(" · "), p_ip: ip };
}

export async function guardarDesafio(id: string) {
  (await cookies()).set(COOKIE_DESAFIO, id, { httpOnly: true, secure: seguro(), sameSite: "strict", path: "/api/auth", maxAge: 300 });
}

export async function tomarDesafio() {
  const c = await cookies();
  const id = c.get(COOKIE_DESAFIO)?.value ?? null;
  c.delete({ name: COOKIE_DESAFIO, path: "/api/auth" });
  return id;
}
