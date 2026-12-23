import { after } from "next/server";
import { rpc } from "@/server/db";
import { enviar, type Aviso, type Sub } from "@/server/push";
import { evaluarCaca, horaCorta, horaDe, type ColorCaca, type Consistencia } from "@/domain/toma";
import { exigirSesion } from "@/server/sesion";
import { error, json, manejar } from "@/server/http";
import { quienDe } from "@/server/validar";

const UUID = /^[0-9a-f-]{36}$/i;
const TIPOS = ["pipi", "caca", "ambos"];
const CONSISTENCIAS = ["liquida", "blanda", "pastosa", "dura"];
const COLORES = ["amarilla", "verde", "cafe", "negra", "roja", "blanca"];

export const GET = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const bebe = new URL(req.url).searchParams.get("bebe") ?? "";
  if (!UUID.test(bebe)) return error("Falta el bebé.");
  return json(await rpc("lechitas_panales_listar", { p_usuario: s.usuario_id, p_bebe: bebe }));
});

export const POST = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const b = await req.json().catch(() => ({}));
  const fecha = new Date(b.cambiadoEn);
  if (!UUID.test(b.bebeId ?? "") || (b.id && !UUID.test(b.id)) || !TIPOS.includes(b.tipo) || Number.isNaN(fecha.getTime()))
    return error("Datos inválidos.");
  const consistencia: Consistencia | null = CONSISTENCIAS.includes(b.consistencia) ? b.consistencia : null;
  const color: ColorCaca | null = COLORES.includes(b.color) ? b.color : null;
  const mucosidad = b.mucosidad === true;
  const quien = quienDe(b.quien);
  if (quien === false) return error("Revisa quién lo hizo (máximo 30 letras).");
  const fila = await rpc("lechitas_panal_guardar", {
    p_usuario: s.usuario_id,
    p_bebe: b.bebeId,
    p_id: b.id ?? null,
    p_en: fecha.toISOString(),
    p_tipo: b.tipo,
    p_consistencia: consistencia,
    p_color: color,
    p_mucosidad: mucosidad,
    p_quien: quien,
  });
  // Si la caca tiene una señal de alerta, avisa también al resto de la familia.
  const alerta = b.tipo !== "pipi" ? evaluarCaca({ consistencia, color, mucosidad }) : null;
  if (alerta && alerta.nivel !== "atento" && b.nueva === true) {
    after(async () => {
      const o = await rpc<{ nombre: string; bebe: string; subs: Sub[] }>("lechitas_subs_otros", {
        p_usuario: s.usuario_id,
        p_bebe: b.bebeId,
      });
      await enviar({
        titulo: `⚠️ ${alerta.titulo}`,
        cuerpo: `${o.nombre} lo anotó a las ${horaCorta(horaDe(fecha, "America/Santiago"))}. Abre la app de ${o.bebe} para ver qué hacer.`,
        tag: "alerta-panal",
        subs: o.subs,
      });
    });
  }
  if (b.nueva === true)
    after(async () =>
      enviar(await rpc<Aviso | null>("lechitas_aviso_turno", { p_usuario: s.usuario_id, p_bebe: b.bebeId, p_tipo: "panal" })),
    );
  return json(fila);
});

export const DELETE = manejar(async (req: Request) => {
  const s = await exigirSesion();
  const q = new URL(req.url).searchParams;
  const bebe = q.get("bebe") ?? "";
  const id = q.get("id") ?? "";
  if (!UUID.test(bebe) || !UUID.test(id)) return error("Datos inválidos.");
  await rpc("lechitas_panal_borrar", { p_usuario: s.usuario_id, p_bebe: bebe, p_id: id });
  return json({ ok: true });
});
