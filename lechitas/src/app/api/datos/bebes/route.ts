import { rpc } from "@/server/db";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";

type Bebe = { id: string };

// Todos los bebés de los que el usuario es cuidador, ordenados por antigüedad.
export const GET = manejar(async () => {
  const s = await exigirSesion();
  return json(await rpc<Bebe[]>("lechitas_bebes", { p_usuario: s.usuario_id }));
});

// Crea un bebé y vincula al usuario actual como cuidador.
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const { nombre, nacimiento, zona } = await req.json().catch(() => ({}));
  if (typeof nombre !== "string" || !nombre.trim()) return error("Falta el nombre.");
  const b = await rpc<Bebe | { error: string }>("lechitas_crear_bebe", {
    p_usuario: s.usuario_id,
    p_nombre: nombre,
    p_nacimiento: typeof nacimiento === "string" && nacimiento ? nacimiento : null,
    p_zona: typeof zona === "string" && zona ? zona : null,
  });
  if (b && typeof b === "object" && "error" in b) return error("No se pudo crear el bebé.");
  return json(b);
});
