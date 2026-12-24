import { after } from "next/server";
import { rpc } from "@/server/db";
import { enviar, type Sub } from "@/server/push";
import { duracion, horaCorta, horaDe } from "@/domain/toma";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { bebeDe, bebeEId, quienDe, UUID } from "@/server/validar";

const ERRORES: Record<string, string> = {
  ya_durmiendo: "Ya está anotado que se durmió.",
  no_durmiendo: "No hay un sueño en curso.",
  antes_de_inicio: "La hora en que despertó debe ser después de la que se durmió.",
  muy_largo: "Un sueño no puede durar más de 18 horas. Revisa las horas.",
  se_cruza: "Se cruza con otro sueño ya anotado.",
  no_encontrado: "No se encontró ese sueño.",
};

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = bebeDe(req);
  if (!bebe) return error("Falta el bebé.");
  return json(await rpc("lechitas_suenos_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

// accion: "iniciar" | "terminar" (con `en`) o "guardar" (con id?, inicio, fin).
export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id))) return error("Datos inválidos.");
  const fecha = (v: unknown) => (typeof v === "string" && !Number.isNaN(new Date(v).getTime()) ? new Date(v).toISOString() : null);
  const base = { p_usuario: s.usuario_id, p_bebe: b.bebeId };
  const quien = quienDe(b.quien);
  if (quien === false) return error("Revisa quién lo hizo (máximo 30 letras).");
  let r: { error?: string; sueno?: unknown };
  if (b.accion === "iniciar" || b.accion === "terminar") {
    const en = fecha(b.en);
    if (!en) return error("Hora inválida.");
    if (new Date(en).getTime() > Date.now() + 5 * 60_000) return error("La hora no puede ser en el futuro.");
    r = await rpc(
      b.accion === "iniciar" ? "lechitas_sueno_iniciar" : "lechitas_sueno_terminar",
      b.accion === "iniciar" ? { ...base, p_en: en, p_quien: quien } : { ...base, p_en: en },
    );
  } else if (b.accion === "guardar") {
    const inicio = fecha(b.inicio);
    const fin = b.fin === null ? null : fecha(b.fin);
    if (!inicio || (b.fin !== null && !fin)) return error("Horas inválidas.");
    r = await rpc("lechitas_sueno_guardar", { ...base, p_id: b.id ?? null, p_inicio: inicio, p_fin: fin, p_quien: quien });
  } else return error("Acción inválida.");
  if (r.error) return error(ERRORES[r.error] ?? "No se pudo guardar.", 409);
  // Se durmió o despertó: avisa al resto de la familia (la web y la app pasan por aquí).
  if (b.accion === "iniciar" || b.accion === "terminar") {
    const sueno = r.sueno as { inicio: string; fin: string | null };
    after(async () => {
      const o = await rpc<{ nombre: string; bebe: string; subs: Sub[] }>("lechitas_subs_otros", {
        p_usuario: s.usuario_id,
        p_bebe: b.bebeId,
      });
      const hora = (iso: string) => horaCorta(horaDe(new Date(iso), "America/Santiago"));
      const durmio = sueno.fin ? (new Date(sueno.fin).getTime() - new Date(sueno.inicio).getTime()) / 60_000 : 0;
      await enviar(
        b.accion === "iniciar"
          ? { titulo: `😴 ${o.bebe} se durmió`, cuerpo: `A las ${hora(sueno.inicio)}. Lo anotó ${o.nombre}.`, tag: "sueno", subs: o.subs }
          : {
              titulo: `☀️ ${o.bebe} despertó`,
              cuerpo: `Durmió ${duracion(durmio)} (desde las ${hora(sueno.inicio)}). Lo anotó ${o.nombre}.`,
              tag: "sueno",
              subs: o.subs,
            },
      );
    });
  }
  return json(r.sueno);
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const p = bebeEId(req);
  if (!p) return error("Datos inválidos.");
  await rpc("lechitas_sueno_borrar", { p_usuario: s.usuario_id, p_bebe: p.bebe, p_id: p.id });
  return json({ ok: true });
});
