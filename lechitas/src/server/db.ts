import "server-only";
import { createClient } from "@supabase/supabase-js";

// El servidor llama funciones de Postgres que exigen la clave del servidor.
// La clave pública de Supabase sola no permite leer ni escribir nada.
const sb = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

export class DbError extends Error {}

export async function rpc<T>(fn: string, args: Record<string, unknown> = {}): Promise<T> {
  const clave = process.env.LECHITAS_SERVER_KEY;
  if (!clave) throw new DbError("Falta LECHITAS_SERVER_KEY");
  const { data, error } = await sb.rpc(fn, { p_clave: clave, ...args });
  if (error) throw new DbError(error.message);
  return data as T;
}
