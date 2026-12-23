// Dominio de Lechitas: sin dependencias de framework ni de Supabase.

/** Quién lo hizo, si no fue quien lo anotó: alguien de la familia (hechoPor) o de fuera (hechoPorNombre). */
export type QuienLoHizo = { hechoPor?: string | null; hechoPorNombre?: string | null };

/** "Fernanda", o "Abuela · anotó Nico" cuando lo anotó otra persona. */
export function quienLoHizo(r: { registradoPor: string | null } & QuienLoHizo, nombres: Map<string, string>): string | undefined {
  const anoto = r.registradoPor ? nombres.get(r.registradoPor) : undefined;
  const hizo = r.hechoPorNombre ?? (r.hechoPor ? nombres.get(r.hechoPor) : undefined);
  if (!hizo) return anoto;
  return anoto && hizo !== anoto ? `${hizo} · anotó ${anoto}` : hizo;
}

export type Toma = {
  id: string;
  bebeId: string;
  tomadaEn: Date;
  ml: number;
  aprox: boolean;
  registradoPor: string | null;
} & QuienLoHizo;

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

/** Resumen de un periodo. Excluye `hasta` y los días posteriores (el día en curso está incompleto). */
export function reporte(periodo: Periodo, porDia: Map<string, Toma[]>, meta: number, hasta?: string): Reporte {
  const con = periodo.dias.filter((d) => (!hasta || d < hasta) && (porDia.get(d)?.length ?? 0) > 0);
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
export type Consistencia = "liquida" | "blanda" | "pastosa" | "dura";
export type ColorCaca = "amarilla" | "verde" | "cafe" | "negra" | "roja" | "blanca";
export type DetalleCaca = { consistencia: Consistencia | null; color: ColorCaca | null; mucosidad: boolean };
export type Panal = { id: string; bebeId: string; cambiadoEn: Date; tipo: TipoPanal; registradoPor: string | null } & DetalleCaca & QuienLoHizo;

export const CONSISTENCIAS: { id: Consistencia; texto: string }[] = [
  { id: "liquida", texto: "Líquida / diarrea" },
  { id: "blanda", texto: "Blanda" },
  { id: "pastosa", texto: "Pastosa" },
  { id: "dura", texto: "Dura / bolitas" },
];

export const COLORES: { id: ColorCaca; texto: string; hex: string }[] = [
  { id: "amarilla", texto: "Amarilla / mostaza", hex: "#e0b23a" },
  { id: "verde", texto: "Verde", hex: "#6f8f3a" },
  { id: "cafe", texto: "Café", hex: "#8a5a32" },
  { id: "negra", texto: "Negra", hex: "#1f1a17" },
  { id: "roja", texto: "Roja / con sangre", hex: "#c62828" },
  { id: "blanca", texto: "Blanca, gris o pálida", hex: "#e8e4dc" },
];

export type Alerta = { nivel: "urgente" | "consultar" | "atento"; titulo: string; texto: string };

/**
 * Señales de alerta en la caca, según guías pediátricas (AAP / healthychildren.org).
 * Orientativo: no reemplaza la evaluación del pediatra.
 */
export function evaluarCaca(d: DetalleCaca, diarreasHoy = 0): Alerta | null {
  if (d.color === "blanca")
    return {
      nivel: "urgente",
      titulo: "Caca blanca, gris o muy pálida",
      texto:
        "Es una señal de alerta: puede indicar un problema del hígado o de la bilis. Consulta hoy mismo con el pediatra o en un servicio de urgencia.",
    };
  if (d.color === "roja")
    return {
      nivel: "urgente",
      titulo: "Caca roja o con sangre",
      texto:
        "Puede ser sangre. Consulta hoy con el pediatra; si hay bastante sangre, tiene fiebre o está decaída, ve a urgencia. (Algunos remedios, como la amoxicilina, también pueden teñirla de rojo.)",
    };
  if (d.color === "negra")
    return {
      nivel: "urgente",
      titulo: "Caca negra",
      texto: "Pasados los primeros días de vida puede ser sangre digerida. Consulta hoy con el pediatra.",
    };
  if (d.consistencia === "liquida")
    return {
      nivel: diarreasHoy >= 3 ? "urgente" : "consultar",
      titulo: diarreasHoy >= 3 ? `Diarrea: ya van ${diarreasHoy} hoy` : "Diarrea",
      texto:
        "En guaguas pequeñas la diarrea puede deshidratar. Consulta hoy si se repite, tiene fiebre, vomita, moja menos pañales, tiene la boca seca, llora sin lágrimas o está decaída.",
    };
  if (d.mucosidad)
    return {
      nivel: "atento",
      titulo: "Caca con mucosidad",
      texto: "Suele no ser grave. Si se repite, o viene con sangre, fiebre o diarrea, coméntalo con el pediatra.",
    };
  return null;
}

export function diarreasDelDia(panales: Panal[] = []) {
  return panales.filter((p) => p.tipo !== "pipi" && p.consistencia === "liquida").length;
}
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

/* ---------- salud: crecimiento, vacunas y controles ---------- */

export type Medicion = { id: string; fecha: string; pesoG: number | null; tallaCm: number | null; cabezaCm: number | null; nota: string };
export type Vacuna = {
  codigo: string;
  meses: number;
  nombre: string;
  detalle: string;
  fechaSugerida: string;
  puestaEn: string | null;
};
/** Vacuna complementaria (fuera del PNI). `puesta: false` = programada para `fecha`. */
export type VacunaExtra = { id: string; nombre: string; dosis: string; fecha: string; puesta: boolean; nota: string; registradoPor: string | null };
export const VACUNAS_SUGERIDAS = ["Meningococo B", "Rotavirus", "Influenza", "Varicela", "Hepatitis A", "COVID-19", "Nirsevimab (VRS)"];

/** Examen médico. `realizado: false` = programado para `fecha`. */
export type Examen = { id: string; nombre: string; fecha: string; realizado: boolean; resultado: string; nota: string; registradoPor: string | null };
export const EXAMENES_SUGERIDOS = ["Ecografía de caderas", "Radiografía de pelvis", "Hemograma", "Examen de orina", "Screening auditivo", "Ecografía cerebral", "Ferritina"];

/** Entrada del diario: qué pasó (un llanto, una noche difícil…) y qué funcionó. */
export type EntradaDiario = {
  id: string;
  fecha: string;
  hora: string | null;
  etiquetas: string[];
  quePaso: string;
  queFunciono: string;
  registradoPor: string | null;
};
export const ETIQUETAS_DIARIO = [
  { id: "llanto", texto: "Llanto" },
  { id: "colicos", texto: "Cólicos" },
  { id: "gases", texto: "Gases" },
  { id: "sueno", texto: "Sueño" },
  { id: "alimentacion", texto: "Alimentación" },
  { id: "piel", texto: "Piel" },
  { id: "fiebre", texto: "Fiebre" },
  { id: "animo", texto: "Ánimo" },
  { id: "otro", texto: "Otro" },
] as const;

export type Cita = { id: string; fechaHora: Date; titulo: string; lugar: string; nota: string };

export const formatoPeso = (g: number) =>
  `${(g / 1000).toLocaleString("es-CL", { minimumFractionDigits: 2, maximumFractionDigits: 3 })} kg`;

export function etapaVacuna(meses: number) {
  return meses === 0 ? "Al nacer" : `${meses} meses`;
}

/** Agrupa las vacunas por edad y marca la etapa siguiente pendiente. */
export function etapasVacunas(vacunas: Vacuna[]) {
  const porMes = new Map<number, Vacuna[]>();
  for (const v of vacunas) (porMes.get(v.meses) ?? porMes.set(v.meses, []).get(v.meses)!).push(v);
  const etapas = [...porMes.entries()].map(([meses, vs]) => ({
    meses,
    fecha: vs[0].fechaSugerida,
    vacunas: vs,
    completa: vs.every((v) => v.puestaEn),
  }));
  const siguiente = etapas.find((e) => !e.completa) ?? null;
  return { etapas, siguiente };
}

/* ---------- sueño ---------- */

export type Sueno = { id: string; inicio: Date; fin: Date | null; registradoPor: string | null } & QuienLoHizo;

/** Noche: los sueños que empiezan entre las 19:00 y las 05:59. El resto son siestas. */
export const esNoche = (s: Sueno, tz: string) => {
  const h = Number(horaDe(s.inicio, tz).slice(0, 2));
  return h >= 19 || h < 6;
};

/** Minutos dormidos dentro de un día calendario (corta los sueños que cruzan la medianoche). */
export function minutosSueno(suenos: Sueno[], dia: string, tz: string, ahora: Date) {
  const desde = instanteDe(dia, "00:00", tz).getTime();
  const hasta = instanteDe(sumarDias(dia, 1), "00:00", tz).getTime();
  let siesta = 0;
  let noche = 0;
  for (const s of suenos) {
    const a = Math.max(s.inicio.getTime(), desde);
    const b = Math.min((s.fin ?? ahora).getTime(), hasta);
    if (b <= a) continue;
    const min = (b - a) / 60_000;
    if (esNoche(s, tz)) noche += min;
    else siesta += min;
  }
  return { total: Math.round(siesta + noche), siesta: Math.round(siesta), noche: Math.round(noche) };
}

/** Minutos despierta en un día: lo transcurrido del día (hasta ahora si es hoy) menos lo dormido. */
export function minutosDespierta(suenos: Sueno[], dia: string, tz: string, ahora: Date) {
  const desde = instanteDe(dia, "00:00", tz).getTime();
  const hasta = Math.min(instanteDe(sumarDias(dia, 1), "00:00", tz).getTime(), ahora.getTime());
  if (hasta <= desde) return 0;
  return Math.max(0, Math.round((hasta - desde) / 60_000) - minutosSueno(suenos, dia, tz, ahora).total);
}

export function duracion(min: number) {
  const m = Math.max(0, Math.round(min));
  const h = Math.floor(m / 60);
  const r = m % 60;
  return h ? (r ? `${h} h ${r} min` : `${h} h`) : `${r} min`;
}

/** Sueños que tocan un día (para la lista), del más reciente al más antiguo. */
export function suenosDelDia(suenos: Sueno[], dia: string, tz: string, ahora: Date) {
  const desde = instanteDe(dia, "00:00", tz).getTime();
  const hasta = instanteDe(sumarDias(dia, 1), "00:00", tz).getTime();
  return suenos
    .filter((s) => s.inicio.getTime() < hasta && (s.fin ?? ahora).getTime() > desde)
    .sort((a, b) => b.inicio.getTime() - a.inicio.getTime());
}

/* ---------- comparación por hora ---------- */

/** ml acumulados en un día hasta cierto minuto del día (0–1440), en la zona del bebé. */
export function acumuladoHasta(tomas: Toma[] = [], tz: string, minuto: number) {
  let ml = 0;
  for (const t of tomas) {
    const [h, m] = horaDe(t.tomadaEn, tz).split(":").map(Number);
    if (h * 60 + m <= minuto) ml += t.ml;
  }
  return ml;
}

export type Comparacion = {
  corte: number; // minuto del día usado para comparar
  hoy: number;
  ayer: number | null;
  promedio: number | null; // promedio de los 7 días anteriores con registro
  diasPromedio: number;
  curvas: { hoy: number[]; ayer: number[] | null; promedio: number[] | null }; // cada 30 min, 49 puntos
};

/** Compara un día con el anterior y con el promedio de los 7 días previos, a la misma hora. */
export function compararDia(dia: string, porDia: Map<string, Toma[]>, tz: string, corte: number): Comparacion {
  const pasos = Array.from({ length: 49 }, (_, i) => i * 30);
  const curva = (d: string) => pasos.map((m) => acumuladoHasta(porDia.get(d), tz, m));
  const ayerKey = sumarDias(dia, -1);
  const tieneAyer = (porDia.get(ayerKey)?.length ?? 0) > 0;
  const previos = Array.from({ length: 7 }, (_, i) => sumarDias(dia, -1 - i)).filter((d) => (porDia.get(d)?.length ?? 0) > 0);
  const curvasPrev = previos.map(curva);
  const promCurva = curvasPrev.length
    ? pasos.map((_, i) => Math.round(curvasPrev.reduce((s, c) => s + c[i], 0) / curvasPrev.length))
    : null;
  return {
    corte,
    hoy: acumuladoHasta(porDia.get(dia), tz, corte),
    ayer: tieneAyer ? acumuladoHasta(porDia.get(ayerKey), tz, corte) : null,
    promedio: previos.length
      ? Math.round(previos.reduce((s, d) => s + acumuladoHasta(porDia.get(d), tz, corte), 0) / previos.length)
      : null,
    diasPromedio: previos.length,
    curvas: { hoy: curva(dia), ayer: tieneAyer ? curva(ayerKey) : null, promedio: promCurva },
  };
}

/* ---------- juegos y actividades ---------- */

export type TipoActividad = "tummy" | "gimnasio" | "lectura" | "musica" | "bano" | "paseo" | "piel" | "gorjeos" | "estimulacion" | "pantalla" | "otro";
export type Actividad = { id: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string; registradoPor: string | null };

export const ACTIVIDADES: { id: TipoActividad; texto: string; emoji: string }[] = [
  { id: "tummy", texto: "Tummy time", emoji: "🐢" },
  { id: "gimnasio", texto: "Gimnasio / alfombra", emoji: "🧸" },
  { id: "lectura", texto: "Lectura", emoji: "📖" },
  { id: "musica", texto: "Música / canto", emoji: "🎵" },
  { id: "bano", texto: "Baño", emoji: "🛁" },
  { id: "paseo", texto: "Paseo", emoji: "🌳" },
  { id: "piel", texto: "Piel a piel", emoji: "🤱" },
  { id: "gorjeos", texto: "Gorjeos", emoji: "🗣️" },
  { id: "estimulacion", texto: "Estimulación", emoji: "🌈" },
  { id: "pantalla", texto: "Pantalla", emoji: "📺" },
  { id: "otro", texto: "Otro juego", emoji: "✨" },
];
export const infoActividad = (t: TipoActividad) => ACTIVIDADES.find((a) => a.id === t)!;

/** Minutos por tipo de actividad dentro de un día (corta en la medianoche). */
export function minutosActividades(acts: Actividad[], dia: string, tz: string, ahora: Date) {
  const desde = instanteDe(dia, "00:00", tz).getTime();
  const hasta = instanteDe(sumarDias(dia, 1), "00:00", tz).getTime();
  const porTipo = new Map<TipoActividad, number>();
  let total = 0;
  for (const a of acts) {
    const ini = Math.max(a.inicio.getTime(), desde);
    const fin = Math.min((a.fin ?? ahora).getTime(), hasta);
    if (fin <= ini) continue;
    const min = (fin - ini) / 60_000;
    porTipo.set(a.tipo, (porTipo.get(a.tipo) ?? 0) + min);
    total += min;
  }
  return { total: Math.round(total), porTipo };
}

export function actividadesDelDia(acts: Actividad[], dia: string, tz: string, ahora: Date) {
  const desde = instanteDe(dia, "00:00", tz).getTime();
  const hasta = instanteDe(sumarDias(dia, 1), "00:00", tz).getTime();
  return acts
    .filter((a) => a.inicio.getTime() < hasta && (a.fin ?? ahora).getTime() > desde)
    .sort((x, y) => y.inicio.getTime() - x.inicio.getTime());
}

/** Duración con segundos para el contador en vivo (mm:ss o h:mm:ss). */
export function cronometro(ms: number) {
  const s = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const ss = String(s % 60).padStart(2, "0");
  return h ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
}
