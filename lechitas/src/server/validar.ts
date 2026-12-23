import "server-only";

export const UUID = /^[0-9a-f-]{36}$/i;
export const FECHA = /^\d{4}-\d{2}-\d{2}$/;

export function bebeDe(req: Request) {
  const b = new URL(req.url).searchParams.get("bebe") ?? "";
  return UUID.test(b) ? b : null;
}

export function bebeEId(req: Request) {
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  return UUID.test(bebe) && UUID.test(id) ? { bebe, id } : null;
}

export const texto = (v: unknown, max: number) => (typeof v === "string" ? v.slice(0, max) : "");
export const numeroOpc = (v: unknown, min: number, max: number) =>
  v === null || v === undefined || v === "" ? null : typeof v === "number" && v >= min && v <= max ? v : NaN;

/** "Quién lo hizo" en tomas, pañales y sueños. undefined: no se manda (no cambia); {}: yo;
 *  { id }: alguien de la familia; { nombre }: alguien de fuera. false = inválido. */
export function quienDe(v: unknown): { id?: string; nombre?: string } | null | false {
  if (v === undefined) return null;
  if (v === null || typeof v !== "object") return false;
  const o = v as { id?: unknown; nombre?: unknown };
  if (o.id !== undefined) return typeof o.id === "string" && UUID.test(o.id) ? { id: o.id } : false;
  if (o.nombre !== undefined) {
    const n = typeof o.nombre === "string" ? o.nombre.trim() : "";
    return n && n.length <= 30 ? { nombre: n } : false;
  }
  return {};
}
