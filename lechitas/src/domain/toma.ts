// Dominio de Lechitas: sin dependencias de framework ni de Supabase.

export type Toma = {
  id: string;
  bebeId: string;
  tomadaEn: Date;
  ml: number;
  aprox: boolean;
  registradoPor: string | null;
};

export type Bebe = {
  id: string;
  nombre: string;
  nacimiento: string | null; // YYYY-MM-DD
  metaMl: number;
  zonaHoraria: string;
};

export type NuevaToma = { bebeId: string; tomadaEn: Date; ml: number; aprox: boolean };
export type CambiosToma = Partial<Pick<Toma, "tomadaEn" | "ml" | "aprox">>;

export const ML_MAX = 1000;

export function validarMl(ml: number): string | null {
  if (!Number.isFinite(ml) || ml <= 0) return "Ingresa los ml de la toma.";
  if (!Number.isInteger(ml)) return "Usa ml enteros.";
  if (ml > ML_MAX) return `Máximo ${ML_MAX} ml por toma.`;
  return null;
}

/* ---------- fechas en la zona horaria del bebé ---------- */

const partsCache = new Map<string, Intl.DateTimeFormat>();
function fmt(tz: string) {
  let f = partsCache.get(tz);
  if (!f) {
    f = new Intl.DateTimeFormat("en-CA", {
      timeZone: tz,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    });
    partsCache.set(tz, f);
  }
  return f;
}

function partes(d: Date, tz: string) {
  const p = Object.fromEntries(
    fmt(tz)
      .formatToParts(d)
      .map((x) => [x.type, x.value]),
  );
  return { y: +p.year, m: +p.month, d: +p.day, h: +p.hour, mi: +p.minute };
}

const pad = (n: number) => String(n).padStart(2, "0");

/** Día calendario (YYYY-MM-DD) de un instante en la zona dada. */
export function diaDe(instante: Date, tz: string): string {
  const p = partes(instante, tz);
  return `${p.y}-${pad(p.m)}-${pad(p.d)}`;
}

/** Hora HH:MM de un instante en la zona dada. */
export function horaDe(instante: Date, tz: string): string {
  const p = partes(instante, tz);
  return `${pad(p.h)}:${pad(p.mi)}`;
}

/** Convierte día + hora locales de la zona a un instante. Resuelve el cambio de horario. */
export function instanteDe(dia: string, hora: string, tz: string): Date {
  const [y, m, d] = dia.split("-").map(Number);
  const [h, mi] = hora.split(":").map(Number);
  const objetivo = Date.UTC(y, m - 1, d, h, mi);
  let t = objetivo;
  for (let i = 0; i < 3; i++) {
    const p = partes(new Date(t), tz);
    const visto = Date.UTC(p.y, p.m - 1, p.d, p.h, p.mi);
    if (visto === objetivo) break;
    t += objetivo - visto;
  }
  return new Date(t);
}

export function sumarDias(dia: string, n: number): string {
  const [y, m, d] = dia.split("-").map(Number);
  const x = new Date(Date.UTC(y, m - 1, d + n));
  return `${x.getUTCFullYear()}-${pad(x.getUTCMonth() + 1)}-${pad(x.getUTCDate())}`;
}

export function diaComoFecha(dia: string): Date {
  const [y, m, d] = dia.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d, 12));
}

/** 0 = lunes … 6 = domingo */
export function diaSemana(dia: string): number {
  return (diaComoFecha(dia).getUTCDay() + 6) % 7;
}

/* ---------- agregados ---------- */

export function agruparPorDia(tomas: Toma[], tz: string): Map<string, Toma[]> {
  const m = new Map<string, Toma[]>();
  for (const t of tomas) {
    const k = diaDe(t.tomadaEn, tz);
    const arr = m.get(k);
    if (arr) arr.push(t);
    else m.set(k, [t]);
  }
  for (const arr of m.values()) arr.sort((a, b) => a.tomadaEn.getTime() - b.tomadaEn.getTime());
  return m;
}

export const totalMl = (tomas: Toma[] = []) => tomas.reduce((s, t) => s + t.ml, 0);

export type Periodo = { dias: string[]; titulo: string };

export function semanaDe(hoy: string, offset: number): Periodo {
  const lunes = sumarDias(hoy, -diaSemana(hoy) + 7 * offset);
  const dias = Array.from({ length: 7 }, (_, i) => sumarDias(lunes, i));
  return { dias, titulo: `Semana del ${etiquetaCorta(dias[0])} al ${etiquetaCorta(dias[6])}` };
}

/** Meses de vida: del día de nacimiento de un mes al día anterior del mes siguiente. */
export function mesDeVida(hoy: string, nacimiento: string, offset: number): Periodo {
  const [ny, nm, nd] = nacimiento.split("-").map(Number);
  const [hy, hm, hd] = hoy.split("-").map(Number);
  let n = (hy - ny) * 12 + (hm - nm) - (hd < nd ? 1 : 0) + offset;
  if (n < 0) n = 0;
  const inicio = fechaMes(ny, nm - 1 + n, nd);
  const fin = sumarDias(fechaMes(ny, nm + n, nd), -1);
  const dias: string[] = [];
  for (let d = inicio; d <= fin; d = sumarDias(d, 1)) dias.push(d);
  return { dias, titulo: `Mes ${n + 1} de vida (${etiquetaCorta(inicio)} – ${etiquetaCorta(fin)})` };
}

function fechaMes(y: number, mesIdx: number, dia: number): string {
  const ultimo = new Date(Date.UTC(y, mesIdx + 1, 0)).getUTCDate();
  const x = new Date(Date.UTC(y, mesIdx, Math.min(dia, ultimo)));
  return `${x.getUTCFullYear()}-${pad(x.getUTCMonth() + 1)}-${pad(x.getUTCDate())}`;
}

export type Reporte = {
  diasConRegistro: number;
  promedio: number;
  diasConMeta: number;
  total: number;
  tomas: number;
  mlPorToma: number;
  max: { dia: string; ml: number } | null;
  min: { dia: string; ml: number } | null;
};

export function reporte(periodo: Periodo, porDia: Map<string, Toma[]>, meta: number): Reporte {
  const con = periodo.dias.filter((d) => (porDia.get(d)?.length ?? 0) > 0);
  const tots = con.map((d) => ({ dia: d, ml: totalMl(porDia.get(d)) }));
  const total = tots.reduce((s, x) => s + x.ml, 0);
  const tomas = con.reduce((s, d) => s + (porDia.get(d)?.length ?? 0), 0);
  return {
    diasConRegistro: con.length,
    promedio: con.length ? Math.round(total / con.length) : 0,
    diasConMeta: tots.filter((x) => x.ml >= meta).length,
    total,
    tomas,
    mlPorToma: tomas ? Math.round(total / tomas) : 0,
    max: tots.length ? tots.reduce((a, b) => (b.ml > a.ml ? b : a)) : null,
    min: tots.length ? tots.reduce((a, b) => (b.ml < a.ml ? b : a)) : null,
  };
}

/* ---------- etiquetas ---------- */

export function etiquetaCorta(dia: string): string {
  return diaComoFecha(dia).toLocaleDateString("es-CL", { day: "numeric", month: "short", timeZone: "UTC" });
}

export function etiquetaSemana(dia: string): string {
  const f = diaComoFecha(dia);
  return `${f.toLocaleDateString("es-CL", { weekday: "short", timeZone: "UTC" })} ${f.getUTCDate()}`;
}

export function etiquetaLarga(dia: string): string {
  return diaComoFecha(dia).toLocaleDateString("es-CL", { weekday: "long", day: "numeric", month: "short", timeZone: "UTC" });
}

export const horaCorta = (hhmm: string) => hhmm.replace(/^0(\d)/, "$1");

/* ---------- pañales e hitos ---------- */

export type TipoPanal = "pipi" | "caca" | "ambos";
export type Panal = { id: string; bebeId: string; cambiadoEn: Date; tipo: TipoPanal; registradoPor: string | null };
export type Hito = { id: string; fecha: string; titulo: string; nota: string; registradoPor: string | null };

export function conteoPanales(panales: Panal[] = []) {
  const pipi = panales.filter((p) => p.tipo !== "caca").length;
  const caca = panales.filter((p) => p.tipo !== "pipi").length;
  return { total: panales.length, pipi, caca };
}

export function agruparPanales(panales: Panal[], tz: string): Map<string, Panal[]> {
  const m = new Map<string, Panal[]>();
  for (const p of panales) {
    const k = diaDe(p.cambiadoEn, tz);
    (m.get(k) ?? m.set(k, []).get(k)!).push(p);
  }
  for (const arr of m.values()) arr.sort((a, b) => a.cambiadoEn.getTime() - b.cambiadoEn.getTime());
  return m;
}

/** Edad en meses y días entre el nacimiento y una fecha (ambos YYYY-MM-DD). */
export function edadEn(nacimiento: string, fecha: string): string {
  const [ny, nm, nd] = nacimiento.split("-").map(Number);
  const [fy, fm, fd] = fecha.split("-").map(Number);
  let meses = (fy - ny) * 12 + (fm - nm);
  let dias = fd - nd;
  if (dias < 0) {
    meses--;
    dias += new Date(Date.UTC(fy, fm - 1, 0)).getUTCDate();
  }
  if (meses < 0) return "antes de nacer";
  const m = meses === 0 ? "" : `${meses} ${meses === 1 ? "mes" : "meses"}`;
  const d = dias === 0 ? "" : `${dias} ${dias === 1 ? "día" : "días"}`;
  return [m, d].filter(Boolean).join(" y ") || "el día que nació";
}

/** Hitos típicos sugeridos según los meses de vida (para marcarlos con un toque). */
export const HITOS_SUGERIDOS: { desde: number; hasta: number; titulo: string }[] = [
  { desde: 0, hasta: 3, titulo: "Primera sonrisa" },
  { desde: 0, hasta: 4, titulo: "Sigue objetos con la mirada" },
  { desde: 1, hasta: 4, titulo: "Primeros gorjeos" },
  { desde: 1, hasta: 4, titulo: "Levanta la cabeza boca abajo" },
  { desde: 2, hasta: 5, titulo: "Primera carcajada" },
  { desde: 2, hasta: 5, titulo: "Descubre sus manos" },
  { desde: 3, hasta: 7, titulo: "Se da vuelta sola" },
  { desde: 3, hasta: 7, titulo: "Agarra un juguete" },
  { desde: 4, hasta: 8, titulo: "Reconoce su nombre" },
  { desde: 4, hasta: 9, titulo: "Se sienta con apoyo" },
  { desde: 5, hasta: 8, titulo: "Primera papilla" },
  { desde: 5, hasta: 12, titulo: "Primer diente" },
  { desde: 6, hasta: 10, titulo: "Se sienta sola" },
  { desde: 6, hasta: 11, titulo: "Gatea" },
  { desde: 6, hasta: 11, titulo: "Balbucea ma-ma / pa-pa" },
  { desde: 8, hasta: 13, titulo: "Se para con apoyo" },
  { desde: 8, hasta: 13, titulo: "Aplaude" },
  { desde: 8, hasta: 14, titulo: "Dice chao con la mano" },
  { desde: 9, hasta: 16, titulo: "Primera palabra" },
  { desde: 9, hasta: 18, titulo: "Primeros pasos" },
];

export function mesesDeVida(nacimiento: string, hoy: string): number {
  const [ny, nm, nd] = nacimiento.split("-").map(Number);
  const [hy, hm, hd] = hoy.split("-").map(Number);
  return (hy - ny) * 12 + (hm - nm) - (hd < nd ? 1 : 0);
}
