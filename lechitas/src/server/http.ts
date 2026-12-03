import "server-only";
import { NextResponse } from "next/server";
import { unstable_rethrow } from "next/navigation";
import { NoAutenticado } from "./sesion";

export const json = (data: unknown, status = 200) => NextResponse.json(data, { status });
export const error = (mensaje: string, status = 400) => NextResponse.json({ error: mensaje }, { status });

/** Envuelve un handler: 401 si no hay sesión, 500 con mensaje genérico si algo falla. */
export function manejar<A extends unknown[]>(fn: (...a: A) => Promise<Response>) {
  return async (...a: A) => {
    try {
      return await fn(...a);
    } catch (e) {
      unstable_rethrow(e); // deja pasar las señales internas de Next (p. ej. render dinámico)
      if (e instanceof NoAutenticado) return error("Sesión expirada", 401);
      console.error(e);
      const msg = e instanceof Error && /sin acceso/.test(e.message) ? "Sin acceso" : "Error del servidor";
      return error(msg, 500);
    }
  };
}
