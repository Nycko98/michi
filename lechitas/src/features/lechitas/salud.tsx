"use client";

import { useMemo, useState } from "react";
import { CalendarClock, Check, ChevronDown, FlaskConical, MapPin, Plus, Ruler, Syringe, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import {
  diaComoFecha,
  diaDe,
  edadEn,
  etapaVacuna,
  etapasVacunas,
  etiquetaCorta,
  formatoPeso,
  horaCorta,
  horaDe,
  instanteDe,
  type Cita,
  type Medicion,
  type Vacuna,
  type VacunaExtra,
  VACUNAS_SUGERIDAS,
  type Examen,
  EXAMENES_SUGERIDOS,
} from "@/domain/toma";

type Acciones = {
  guardarMedicion: (m: Omit<Medicion, "id"> & { id?: string }) => Promise<void>;
  borrarMedicion: (id: string) => Promise<void>;
  marcarVacunas: (codigos: string[], fecha: string | null) => Promise<void>;
  guardarCita: (c: Omit<Cita, "id"> & { id?: string }) => Promise<void>;
  borrarCita: (id: string) => Promise<void>;
  guardarVacunaExtra: (v: Omit<VacunaExtra, "id" | "registradoPor"> & { id?: string }) => Promise<void>;
  borrarVacunaExtra: (id: string) => Promise<void>;
  guardarExamen: (e: Omit<Examen, "id" | "registradoPor"> & { id?: string }) => Promise<void>;
  borrarExamen: (id: string) => Promise<void>;
};
type BorradorExamen = Omit<Examen, "id" | "registradoPor"> & { id?: string };
type BorradorVacuna = Omit<VacunaExtra, "id" | "registradoPor"> & { id?: string };

const fechaLarga = (d: string) =>
  diaComoFecha(d).toLocaleDateString("es-CL", { weekday: "short", day: "numeric", month: "short", timeZone: "UTC" });
const diasHasta = (hoy: string, d: string) => Math.round((diaComoFecha(d).getTime() - diaComoFecha(hoy).getTime()) / 86_400_000);
const enDias = (n: number) => (n === 0 ? "hoy" : n === 1 ? "mañana" : n > 1 ? `en ${n} días` : n === -1 ? "ayer" : `hace ${-n} días`);

async function intentar(fn: () => Promise<unknown>, ok?: string) {
  try {
    await fn();
    if (ok) toast.success(ok);
    return true;
  } catch (e) {
    toast.error((e as Error).message);
    return false;
  }
}

export function Salud({
  hoy,
  tz,
  nacimiento,
  nombreBebe,
  mediciones,
  vacunas,
  vacunasExtra,
  examenes,
  nombres,
  citas,
  acciones,
}: {
  hoy: string;
  tz: string;
  nacimiento: string | null;
  nombreBebe: string;
  mediciones: Medicion[];
  vacunas: Vacuna[];
  vacunasExtra: VacunaExtra[];
  examenes: Examen[];
  nombres: Map<string, string>;
  citas: Cita[];
  acciones: Acciones;
}) {
  const { etapas, siguiente } = useMemo(() => etapasVacunas(vacunas), [vacunas]);
  const ahora = new Date();
  const proximas = citas.filter((c) => c.fechaHora >= new Date(ahora.getTime() - 2 * 3600_000));
  const pasadas = citas.filter((c) => c.fechaHora < new Date(ahora.getTime() - 2 * 3600_000)).reverse();
  const [cita, setCita] = useState<(Omit<Cita, "id"> & { id?: string }) | null>(null);
  const [vacunaExtra, setVacunaExtra] = useState<BorradorVacuna | null>(null);
  const programadas = vacunasExtra.filter((v) => !v.puesta).sort((a, b) => a.fecha.localeCompare(b.fecha));
  const [examen, setExamen] = useState<BorradorExamen | null>(null);
  const [medicion, setMedicion] = useState<(Omit<Medicion, "id"> & { id?: string }) | null>(null);

  // Citas y vacunas juntas, de la más próxima a la más lejana (las atrasadas quedan arriba).
  const pendientes: { clave: string; orden: string; icono: React.ReactNode; titulo: string; detalle: string; alerta?: boolean }[] = [
    ...proximas.map((c) => {
      const d = diaDe(c.fechaHora, tz);
      const h = horaDe(c.fechaHora, tz);
      return {
        clave: `cita-${c.id}`,
        orden: `${d}T${h}`,
        icono: <CalendarClock className="size-5" />,
        titulo: c.titulo,
        detalle: `${fechaLarga(d)} a las ${horaCorta(h)} · ${enDias(diasHasta(hoy, d))}${c.lugar ? ` · ${c.lugar}` : ""}`,
      };
    }),
    ...(siguiente
      ? [
          {
            clave: `pni-${siguiente.meses}`,
            orden: `${siguiente.fecha}T00:00`,
            icono: <Syringe className="size-5" />,
            titulo: `Vacunas de ${etapaVacuna(siguiente.meses).toLowerCase()}`,
            detalle: `${fechaLarga(siguiente.fecha)} · ${enDias(diasHasta(hoy, siguiente.fecha))} · ${siguiente.vacunas
              .filter((v) => !v.puestaEn)
              .map((v) => v.nombre)
              .join(", ")}`,
            alerta: diasHasta(hoy, siguiente.fecha) < 0,
          },
        ]
      : []),
    ...programadas.map((v) => ({
      clave: `vx-${v.id}`,
      orden: `${v.fecha}T00:00`,
      icono: <Syringe className="size-5" />,
      titulo: `${v.nombre}${v.dosis ? ` · ${v.dosis}` : ""}`,
      detalle: `${fechaLarga(v.fecha)} · ${enDias(diasHasta(hoy, v.fecha))} · complementaria`,
      alerta: diasHasta(hoy, v.fecha) < 0,
    })),
    ...examenes
      .filter((e) => !e.realizado)
      .map((e) => ({
        clave: `ex-${e.id}`,
        orden: `${e.fecha}T00:00`,
        icono: <FlaskConical className="size-5" />,
        titulo: e.nombre,
        detalle: `${fechaLarga(e.fecha)} · ${enDias(diasHasta(hoy, e.fecha))} · examen`,
        alerta: diasHasta(hoy, e.fecha) < 0,
      })),
  ].sort((a, b) => a.orden.localeCompare(b.orden));

  return (
    <div className="grid gap-6">
      {/* Próximo */}
      <section className="grid gap-2 rounded-[28px] bg-muted p-4 md:p-6">
        <h2 className="text-lg font-black">Próximamente</h2>
        {pendientes.map((p) => (
          <Tarjeta key={p.clave} icono={p.icono} titulo={p.titulo} detalle={p.detalle} alerta={p.alerta} />
        ))}
        {!pendientes.length && <p className="text-muted-foreground">Nada pendiente.</p>}
        <Button variant="secondary" onClick={() => setCita({ fechaHora: instanteDe(hoy, "10:00", tz), titulo: "", lugar: "", nota: "" })}>
          <Plus /> Agendar control o cita
        </Button>
      </section>

      {/* Crecimiento */}
      <Crecimiento
        mediciones={mediciones}
        nacimiento={nacimiento}
        onNueva={() => setMedicion({ fecha: hoy, pesoG: null, tallaCm: null, cabezaCm: null, nota: "" })}
        onEditar={(m) => setMedicion(m)}
      />

      {/* Vacunas */}
      <section>
        <h2 className="mb-1 text-xl font-black">Vacunas (PNI Chile)</h2>
        <p className="mb-3 text-sm text-muted-foreground">Calendario oficial 2026. Marca las que ya le pusieron.</p>
        <div className="grid gap-2">
          {etapas.map((e) => (
            <EtapaVacunas key={e.meses} etapa={e} hoy={hoy} abierta={e === siguiente} onMarcar={acciones.marcarVacunas} />
          ))}
        </div>
      </section>

      {/* Vacunas complementarias */}
      <section>
        <h2 className="mb-1 text-xl font-black">Vacunas complementarias</h2>
        <p className="mb-3 text-sm text-muted-foreground">Las que no están en el calendario oficial: puestas o programadas.</p>
        {vacunasExtra.length > 0 && (
          <ul className="mb-2 grid gap-2">
            {vacunasExtra.map((v) => (
              <li key={v.id}>
                <button
                  onClick={() => setVacunaExtra(v)}
                  className="flex w-full cursor-pointer items-start gap-3 rounded-2xl bg-card p-3 text-left ring-1 ring-border"
                >
                  <span
                    className={cn(
                      "grid size-9 shrink-0 place-items-center rounded-full",
                      v.puesta ? "bg-ok text-white" : "bg-primary/10 text-primary",
                    )}
                  >
                    {v.puesta ? <Check className="size-5" /> : <Syringe className="size-5" />}
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block font-black">
                      {v.nombre}
                      {v.dosis && <span className="font-bold text-muted-foreground"> · {v.dosis}</span>}
                    </span>
                    <span className="block text-sm text-muted-foreground first-letter:uppercase">
                      {v.puesta ? `Puesta el ${fechaLarga(v.fecha)}` : `Programada: ${fechaLarga(v.fecha)} · ${enDias(diasHasta(hoy, v.fecha))}`}
                      {v.registradoPor && nombres.get(v.registradoPor) ? ` · ${nombres.get(v.registradoPor)}` : ""}
                    </span>
                    {v.nota && <span className="mt-1 block text-sm whitespace-pre-line">{v.nota}</span>}
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
        <Button variant="secondary" onClick={() => setVacunaExtra({ nombre: "", dosis: "", fecha: hoy, puesta: true, nota: "" })}>
          <Plus /> Agregar vacuna complementaria
        </Button>
      </section>

      {/* Exámenes */}
      <section>
        <h2 className="mb-1 text-xl font-black">Exámenes</h2>
        <p className="mb-3 text-sm text-muted-foreground">Ecografías, sangre, orina… con su resultado, o programados.</p>
        {examenes.length > 0 && (
          <ul className="mb-2 grid gap-2">
            {examenes.map((e) => (
              <li key={e.id}>
                <button
                  onClick={() => setExamen(e)}
                  className="flex w-full cursor-pointer items-start gap-3 rounded-2xl bg-card p-3 text-left ring-1 ring-border"
                >
                  <span
                    className={cn(
                      "grid size-9 shrink-0 place-items-center rounded-full",
                      e.realizado ? "bg-ok text-white" : "bg-primary/10 text-primary",
                    )}
                  >
                    {e.realizado ? <Check className="size-5" /> : <FlaskConical className="size-5" />}
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block font-black">{e.nombre}</span>
                    <span className="block text-sm text-muted-foreground first-letter:uppercase">
                      {e.realizado ? `Realizado el ${fechaLarga(e.fecha)}` : `Programado: ${fechaLarga(e.fecha)} · ${enDias(diasHasta(hoy, e.fecha))}`}
                      {e.registradoPor && nombres.get(e.registradoPor) ? ` · ${nombres.get(e.registradoPor)}` : ""}
                    </span>
                    {e.resultado && (
                      <span className="mt-1 block text-sm whitespace-pre-line">
                        <b>Resultado:</b> {e.resultado}
                      </span>
                    )}
                    {e.nota && <span className="mt-1 block text-sm whitespace-pre-line text-muted-foreground">{e.nota}</span>}
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
        <Button variant="secondary" onClick={() => setExamen({ nombre: "", fecha: hoy, realizado: true, resultado: "", nota: "" })}>
          <Plus /> Agregar examen
        </Button>
      </section>

      {/* Controles */}
      <section>
        <h2 className="mb-2 text-xl font-black">Controles y citas</h2>
        {proximas.length + pasadas.length === 0 && <p className="text-muted-foreground">Sin citas registradas.</p>}
        <ul className="grid gap-2">
          {[...proximas, ...pasadas].map((c) => (
            <li key={c.id}>
              <button
                onClick={() => setCita(c)}
                className={cn(
                  "flex w-full cursor-pointer items-start gap-3 rounded-2xl p-3 text-left ring-1 ring-border",
                  c.fechaHora < ahora ? "bg-transparent opacity-70" : "bg-card",
                )}
              >
                <CalendarClock className="mt-0.5 size-5 shrink-0 text-primary" />
                <span className="min-w-0 flex-1">
                  <span className="block font-black">{c.titulo}</span>
                  <span className="block text-sm text-muted-foreground capitalize">
                    {fechaLarga(diaDe(c.fechaHora, tz))} · {horaCorta(horaDe(c.fechaHora, tz))}
                  </span>
                  {c.lugar && (
                    <span className="flex items-center gap-1 text-sm text-muted-foreground">
                      <MapPin className="size-3.5" /> {c.lugar}
                    </span>
                  )}
                  {c.nota && <span className="mt-1 block text-sm whitespace-pre-line">{c.nota}</span>}
                </span>
              </button>
            </li>
          ))}
        </ul>
      </section>

      <p className="text-xs text-muted-foreground">
        Les avisamos el día anterior y 2 horas antes de cada cita, y 3 días antes de cada vacuna. {nombreBebe} sigue el calendario desde su
        nacimiento
        {nacimiento ? ` (${etiquetaCorta(nacimiento)})` : ""}.
      </p>

      <Dialog open={!!vacunaExtra} onOpenChange={(o) => !o && setVacunaExtra(null)}>
        <DialogContent className="max-h-[90dvh] overflow-y-auto">
          {vacunaExtra && (
            <FormVacunaExtra key={vacunaExtra.id ?? "nueva"} inicial={vacunaExtra} hoy={hoy} onCerrar={() => setVacunaExtra(null)} acciones={acciones} />
          )}
        </DialogContent>
      </Dialog>
      <Dialog open={!!examen} onOpenChange={(o) => !o && setExamen(null)}>
        <DialogContent className="max-h-[90dvh] overflow-y-auto">
          {examen && <FormExamen key={examen.id ?? "nuevo"} inicial={examen} hoy={hoy} onCerrar={() => setExamen(null)} acciones={acciones} />}
        </DialogContent>
      </Dialog>
      <EditorCita cita={cita} tz={tz} onCerrar={() => setCita(null)} acciones={acciones} />
      <EditorMedicion medicion={medicion} hoy={hoy} nacimiento={nacimiento} onCerrar={() => setMedicion(null)} acciones={acciones} />
    </div>
  );
}

function Tarjeta({ icono, titulo, detalle, alerta }: { icono: React.ReactNode; titulo: string; detalle: string; alerta?: boolean }) {
  return (
    <div className={cn("flex items-start gap-3 rounded-2xl bg-card p-3", alerta && "ring-2 ring-primary")}>
      <span className="grid size-9 shrink-0 place-items-center rounded-full bg-primary/10 text-primary">{icono}</span>
      <div className="min-w-0">
        <div className="font-black">{titulo}</div>
        <div className="text-sm text-muted-foreground first-letter:uppercase">{detalle}</div>
      </div>
    </div>
  );
}

/* ---------- vacunas ---------- */

function EtapaVacunas({
  etapa,
  hoy,
  abierta,
  onMarcar,
}: {
  etapa: ReturnType<typeof etapasVacunas>["etapas"][number];
  hoy: string;
  abierta: boolean;
  onMarcar: (codigos: string[], fecha: string | null) => Promise<void>;
}) {
  const [abrir, setAbrir] = useState(abierta);
  const [fecha, setFecha] = useState(etapa.fecha <= hoy ? etapa.fecha : hoy);
  const pendientes = etapa.vacunas.filter((v) => !v.puestaEn);
  const vencida = !etapa.completa && etapa.fecha < hoy;

  return (
    <div className={cn("rounded-2xl ring-1 ring-border", etapa.completa ? "bg-ok/5" : "bg-card")}>
      <button className="flex w-full cursor-pointer items-center gap-3 p-3 text-left" onClick={() => setAbrir((a) => !a)}>
        <span
          className={cn(
            "grid size-9 shrink-0 place-items-center rounded-full",
            etapa.completa ? "bg-ok text-white" : vencida ? "bg-primary text-primary-foreground" : "bg-muted text-primary",
          )}
        >
          {etapa.completa ? <Check className="size-5" /> : <Syringe className="size-4" />}
        </span>
        <span className="min-w-0 flex-1">
          <span className="block font-black">{etapaVacuna(etapa.meses)}</span>
          <span className="block text-sm text-muted-foreground">
            {etapa.completa
              ? "Completas"
              : `${fechaLarga(etapa.fecha)} · ${pendientes.length} pendiente${pendientes.length === 1 ? "" : "s"}${vencida ? " · ¿ya se las pusieron?" : ""}`}
          </span>
        </span>
        <ChevronDown className={cn("size-5 text-muted-foreground transition-transform", abrir && "rotate-180")} />
      </button>
      {abrir && (
        <div className="grid gap-2 border-t border-border p-3">
          {etapa.vacunas.map((v) => (
            <div key={v.codigo} className="flex items-center gap-2">
              <button
                role="checkbox"
                aria-checked={!!v.puestaEn}
                aria-label={`${v.nombre} ${v.detalle}`}
                onClick={() =>
                  intentar(() => onMarcar([v.codigo], v.puestaEn ? null : fecha), v.puestaEn ? `${v.nombre}: desmarcada` : `${v.nombre} ✓`)
                }
                className={cn(
                  "grid size-7 shrink-0 cursor-pointer place-items-center rounded-lg border-2",
                  v.puestaEn ? "border-ok bg-ok text-white" : "border-border bg-card",
                )}
              >
                {v.puestaEn && <Check className="size-4" />}
              </button>
              <span className="min-w-0 flex-1">
                <span className="block text-[15px] font-extrabold">{v.nombre}</span>
                <span className="block text-xs text-muted-foreground">
                  {v.detalle}
                  {v.puestaEn && ` · puesta el ${etiquetaCorta(v.puestaEn)}`}
                </span>
              </span>
            </div>
          ))}
          {pendientes.length > 0 && (
            <div className="mt-1 flex items-end gap-3">
              <label className="grid flex-1 gap-1 text-xs font-bold text-muted-foreground">
                Fecha en que se las pusieron
                <Input type="date" max={hoy} value={fecha} onChange={(e) => setFecha(e.target.value)} />
              </label>
              <Button
                onClick={() =>
                  intentar(
                    () =>
                      onMarcar(
                        pendientes.map((v) => v.codigo),
                        fecha,
                      ),
                    `Vacunas de ${etapaVacuna(etapa.meses).toLowerCase()} ✓`,
                  )
                }
              >
                Marcar todas
              </Button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

/* ---------- crecimiento ---------- */

type Medida = "peso" | "talla" | "cabeza";
const MEDIDAS: { id: Medida; texto: string; valor: (m: Medicion) => number | null; fmt: (n: number) => string }[] = [
  { id: "peso", texto: "Peso", valor: (m) => m.pesoG, fmt: (g) => formatoPeso(g) },
  { id: "talla", texto: "Talla", valor: (m) => m.tallaCm, fmt: (n) => `${n.toLocaleString("es-CL")} cm` },
  { id: "cabeza", texto: "Cabeza", valor: (m) => m.cabezaCm, fmt: (n) => `${n.toLocaleString("es-CL")} cm` },
];

function Crecimiento({
  mediciones,
  nacimiento,
  onNueva,
  onEditar,
}: {
  mediciones: Medicion[];
  nacimiento: string | null;
  onNueva: () => void;
  onEditar: (m: Medicion) => void;
}) {
  const [medida, setMedida] = useState<Medida>("peso");
  const def = MEDIDAS.find((m) => m.id === medida)!;
  const puntos = mediciones.filter((m) => def.valor(m) !== null).map((m) => ({ fecha: m.fecha, v: def.valor(m)! }));
  const ultima = [...mediciones].reverse();

  return (
    <section>
      <div className="mb-2 flex items-center gap-2">
        <h2 className="mr-auto text-xl font-black">Crecimiento</h2>
        <Button size="sm" onClick={onNueva}>
          <Ruler /> Anotar control
        </Button>
      </div>
      {mediciones.length === 0 ? (
        <p className="text-muted-foreground">Anota el peso y la talla de cada control para ver su curva.</p>
      ) : (
        <>
          <div className="mb-2 flex rounded-full bg-muted p-0.5" role="tablist">
            {MEDIDAS.map((m) => (
              <button
                key={m.id}
                role="tab"
                aria-selected={medida === m.id}
                onClick={() => setMedida(m.id)}
                className={cn(
                  "h-9 flex-1 cursor-pointer rounded-full text-sm font-extrabold",
                  medida === m.id && "bg-primary text-primary-foreground",
                )}
              >
                {m.texto}
              </button>
            ))}
          </div>
          <Grafico puntos={puntos} fmt={def.fmt} nacimiento={nacimiento} />
          <ul className="mt-2">
            {ultima.map((m, i) => {
              const anterior = ultima[i + 1];
              const dif = m.pesoG !== null && anterior?.pesoG ? m.pesoG - anterior.pesoG : null;
              return (
                <li key={m.id}>
                  <button
                    onClick={() => onEditar(m)}
                    className="flex w-full cursor-pointer items-center gap-3 border-b border-border py-2 text-left hover:bg-muted/50"
                  >
                    <span className="w-20 shrink-0 text-sm font-extrabold capitalize">{etiquetaCorta(m.fecha)}</span>
                    <span className="min-w-0 flex-1 text-sm">
                      {[m.pesoG && formatoPeso(m.pesoG), m.tallaCm && `${m.tallaCm} cm`, m.cabezaCm && `PC ${m.cabezaCm} cm`]
                        .filter(Boolean)
                        .join(" · ")}
                      {nacimiento && <span className="block text-xs text-muted-foreground">{edadEn(nacimiento, m.fecha)}</span>}
                    </span>
                    {dif !== null && (
                      <span className={cn("text-xs font-black whitespace-nowrap", dif >= 0 ? "text-ok" : "text-destructive")}>
                        {dif >= 0 ? "+" : ""}
                        {dif} g
                      </span>
                    )}
                  </button>
                </li>
              );
            })}
          </ul>
        </>
      )}
    </section>
  );
}

function Grafico({
  puntos,
  fmt,
  nacimiento,
}: {
  puntos: { fecha: string; v: number }[];
  fmt: (n: number) => string;
  nacimiento: string | null;
}) {
  if (puntos.length === 0) return <p className="py-6 text-center text-sm text-muted-foreground">Sin datos de esta medida.</p>;
  const W = 340,
    H = 170,
    P = { l: 8, r: 8, t: 22, b: 22 };
  const t0 = diaComoFecha(nacimiento ?? puntos[0].fecha).getTime();
  const xs = puntos.map((p) => diaComoFecha(p.fecha).getTime());
  const tMax = Math.max(...xs, t0 + 86_400_000);
  const vMin = Math.min(...puntos.map((p) => p.v));
  const vMax = Math.max(...puntos.map((p) => p.v));
  const pad = (vMax - vMin || vMax * 0.1) * 0.25;
  const x = (t: number) => P.l + ((t - t0) / (tMax - t0)) * (W - P.l - P.r);
  const y = (v: number) => P.t + (1 - (v - (vMin - pad)) / (vMax + pad - (vMin - pad))) * (H - P.t - P.b);
  const ruta = puntos.map((p, i) => `${i ? "L" : "M"}${x(xs[i]).toFixed(1)},${y(p.v).toFixed(1)}`).join(" ");
  const ult = puntos[puntos.length - 1];

  return (
    <svg
      viewBox={`0 0 ${W} ${H}`}
      className="w-full rounded-2xl bg-card ring-1 ring-border"
      role="img"
      aria-label={`Último: ${fmt(ult.v)}`}
    >
      <line x1={P.l} x2={W - P.r} y1={H - P.b} y2={H - P.b} stroke="var(--border)" />
      <path d={ruta} fill="none" stroke="var(--primary)" strokeWidth="3" strokeLinejoin="round" strokeLinecap="round" />
      {puntos.map((p, i) => (
        <circle key={p.fecha + i} cx={x(xs[i])} cy={y(p.v)} r="4.5" fill="var(--card)" stroke="var(--primary)" strokeWidth="2.5" />
      ))}
      <text x={x(xs[xs.length - 1])} y={y(ult.v) - 9} textAnchor="end" fontSize="12" fontWeight="800" fill="var(--foreground)">
        {fmt(ult.v)}
      </text>
      <text x={P.l} y={H - 6} fontSize="10" fill="var(--muted-foreground)">
        {nacimiento ? "Nacimiento" : etiquetaCorta(puntos[0].fecha)}
      </text>
      <text x={W - P.r} y={H - 6} fontSize="10" textAnchor="end" fill="var(--muted-foreground)">
        {etiquetaCorta(ult.fecha)}
      </text>
    </svg>
  );
}

/* ---------- editores ---------- */

const SUGERIDOS_CITA = ["Control niño sano", "Pediatra", "Vacunatorio", "Enfermera", "Nutricionista"];

function FormExamen({
  inicial,
  hoy,
  onCerrar,
  acciones,
}: {
  inicial: BorradorExamen;
  hoy: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [e, setE] = useState(inicial);
  const set = (c: Partial<BorradorExamen>) => setE((x) => ({ ...x, ...c }));
  const guardar = async () => {
    if (!e.nombre.trim()) return toast.error("Escribe qué examen es.");
    if (e.realizado && e.fecha > hoy) return toast.error("Si ya se hizo, la fecha no puede ser futura.");
    if (await intentar(() => acciones.guardarExamen(e), e.realizado ? "Examen registrado" : "Examen programado")) onCerrar();
  };
  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar examen" : "Nuevo examen"}</DialogTitle>
        <DialogDescription>Si lo programas, les avisamos 3 días antes y el mismo día.</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="ex-nombre">Examen</Label>
        <Input id="ex-nombre" value={e.nombre} maxLength={80} onChange={(ev) => set({ nombre: ev.target.value })} placeholder="Ecografía de caderas" />
        <div className="flex flex-wrap gap-1.5">
          {EXAMENES_SUGERIDOS.map((n) => (
            <button
              key={n}
              onClick={() => set({ nombre: n })}
              className={cn(
                "h-8 cursor-pointer rounded-full border px-3 text-xs font-extrabold",
                e.nombre === n ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
              )}
            >
              {n}
            </button>
          ))}
        </div>
      </div>
      <div className="grid grid-cols-2 gap-1 rounded-xl bg-muted p-1" role="radiogroup" aria-label="Estado">
        {[
          { realizado: true, texto: "Ya se hizo" },
          { realizado: false, texto: "Programar" },
        ].map((o) => (
          <button
            key={o.texto}
            role="radio"
            aria-checked={e.realizado === o.realizado}
            onClick={() => set({ realizado: o.realizado })}
            className={cn(
              "cursor-pointer rounded-lg py-1.5 text-sm font-extrabold",
              e.realizado === o.realizado ? "bg-card text-foreground shadow-sm" : "text-muted-foreground",
            )}
          >
            {o.texto}
          </button>
        ))}
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="ex-fecha">{e.realizado ? "Fecha" : "Para el"}</Label>
        <Input id="ex-fecha" type="date" value={e.fecha} onChange={(ev) => set({ fecha: ev.target.value })} />
      </div>
      {e.realizado && (
        <div className="grid gap-1.5">
          <Label htmlFor="ex-res">Resultado (opcional)</Label>
          <textarea
            id="ex-res"
            rows={3}
            maxLength={1000}
            value={e.resultado}
            onChange={(ev) => set({ resultado: ev.target.value })}
            placeholder="Normal, valores, lo que dijo el doctor…"
            className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
          />
        </div>
      )}
      <div className="grid gap-1.5">
        <Label htmlFor="ex-nota">Notas (opcional)</Label>
        <textarea
          id="ex-nota"
          rows={2}
          maxLength={300}
          value={e.nota}
          onChange={(ev) => set({ nota: ev.target.value })}
          placeholder={e.realizado ? "Lugar, quién lo pidió…" : "Ayuno, orden médica, lugar…"}
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <Button size="lg" onClick={guardar}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => (await intentar(() => acciones.borrarExamen(inicial.id!), "Examen eliminado")) && onCerrar()}
        >
          <Trash2 /> Eliminar
        </Button>
      )}
    </>
  );
}

function FormVacunaExtra({
  inicial,
  hoy,
  onCerrar,
  acciones,
}: {
  inicial: BorradorVacuna;
  hoy: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [v, setV] = useState(inicial);
  const set = (c: Partial<BorradorVacuna>) => setV((x) => ({ ...x, ...c }));
  const guardar = async () => {
    if (!v.nombre.trim()) return toast.error("Escribe qué vacuna es.");
    if (v.puesta && v.fecha > hoy) return toast.error("Si ya se la pusieron, la fecha no puede ser futura.");
    if (await intentar(() => acciones.guardarVacunaExtra(v), v.puesta ? "Vacuna registrada" : "Vacuna programada")) onCerrar();
  };
  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar vacuna" : "Vacuna complementaria"}</DialogTitle>
        <DialogDescription>Si la programas, les avisamos 3 días antes y el mismo día.</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="vx-nombre">Vacuna</Label>
        <Input id="vx-nombre" value={v.nombre} maxLength={60} onChange={(e) => set({ nombre: e.target.value })} placeholder="Meningococo B" />
        <div className="flex flex-wrap gap-1.5">
          {VACUNAS_SUGERIDAS.map((n) => (
            <button
              key={n}
              onClick={() => set({ nombre: n })}
              className={cn(
                "h-8 cursor-pointer rounded-full border px-3 text-xs font-extrabold",
                v.nombre === n ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
              )}
            >
              {n}
            </button>
          ))}
        </div>
      </div>
      <div className="grid grid-cols-2 gap-1 rounded-xl bg-muted p-1" role="radiogroup" aria-label="Estado">
        {[
          { puesta: true, texto: "Ya se la pusieron" },
          { puesta: false, texto: "Programar" },
        ].map((o) => (
          <button
            key={o.texto}
            role="radio"
            aria-checked={v.puesta === o.puesta}
            onClick={() => set({ puesta: o.puesta })}
            className={cn(
              "cursor-pointer rounded-lg py-1.5 text-sm font-extrabold",
              v.puesta === o.puesta ? "bg-card text-foreground shadow-sm" : "text-muted-foreground",
            )}
          >
            {o.texto}
          </button>
        ))}
      </div>
      <div className="grid grid-cols-2 gap-3">
        <div className="grid gap-1.5">
          <Label htmlFor="vx-fecha">{v.puesta ? "Fecha" : "Para el"}</Label>
          <Input id="vx-fecha" type="date" value={v.fecha} onChange={(e) => set({ fecha: e.target.value })} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="vx-dosis">Dosis (opcional)</Label>
          <Input id="vx-dosis" value={v.dosis} maxLength={40} onChange={(e) => set({ dosis: e.target.value })} placeholder="1ª dosis" />
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="vx-nota">Notas (opcional)</Label>
        <textarea
          id="vx-nota"
          rows={2}
          maxLength={300}
          value={v.nota}
          onChange={(e) => set({ nota: e.target.value })}
          placeholder="Lugar, lote, reacción…"
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <Button size="lg" onClick={guardar}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => (await intentar(() => acciones.borrarVacunaExtra(inicial.id!), "Vacuna eliminada")) && onCerrar()}
        >
          <Trash2 /> Eliminar
        </Button>
      )}
    </>
  );
}

function EditorCita({
  cita,
  tz,
  onCerrar,
  acciones,
}: {
  cita: (Omit<Cita, "id"> & { id?: string }) | null;
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  return (
    <Dialog open={!!cita} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto">
        {cita && <FormCita key={cita.id ?? "nueva"} inicial={cita} tz={tz} onCerrar={onCerrar} acciones={acciones} />}
      </DialogContent>
    </Dialog>
  );
}

function FormCita({
  inicial,
  tz,
  onCerrar,
  acciones,
}: {
  inicial: Omit<Cita, "id"> & { id?: string };
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [titulo, setTitulo] = useState(inicial.titulo);
  const [dia, setDia] = useState(diaDe(inicial.fechaHora, tz));
  const [hora, setHora] = useState(horaDe(inicial.fechaHora, tz));
  const [lugar, setLugar] = useState(inicial.lugar);
  const [nota, setNota] = useState(inicial.nota);
  const guardar = async () => {
    if (!titulo.trim()) return toast.error("Escribe qué control o cita es.");
    if (
      await intentar(
        () => acciones.guardarCita({ id: inicial.id, titulo, fechaHora: instanteDe(dia, hora, tz), lugar, nota }),
        "Cita guardada",
      )
    )
      onCerrar();
  };
  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar cita" : "Nuevo control o cita"}</DialogTitle>
        <DialogDescription>Les llega un aviso el día anterior y 2 horas antes.</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="c-titulo">¿Qué es?</Label>
        <Input id="c-titulo" value={titulo} maxLength={80} onChange={(e) => setTitulo(e.target.value)} placeholder="Control niño sano" />
        <div className="flex flex-wrap gap-1.5">
          {SUGERIDOS_CITA.map((s) => (
            <button
              key={s}
              onClick={() => setTitulo(s)}
              className="h-8 cursor-pointer rounded-full border border-border bg-card px-3 text-xs font-extrabold"
            >
              {s}
            </button>
          ))}
        </div>
      </div>
      <div className="grid grid-cols-2 gap-3">
        <div className="grid gap-1.5">
          <Label htmlFor="c-dia">Día</Label>
          <Input id="c-dia" type="date" value={dia} onChange={(e) => setDia(e.target.value)} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="c-hora">Hora</Label>
          <Input id="c-hora" type="time" value={hora} onChange={(e) => setHora(e.target.value)} />
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="c-lugar">Lugar (opcional)</Label>
        <Input id="c-lugar" value={lugar} maxLength={120} onChange={(e) => setLugar(e.target.value)} placeholder="CESFAM, clínica…" />
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="c-nota">Notas (opcional)</Label>
        <textarea
          id="c-nota"
          rows={3}
          maxLength={500}
          value={nota}
          onChange={(e) => setNota(e.target.value)}
          placeholder="Preguntas para el pediatra, indicaciones…"
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <Button size="lg" onClick={guardar}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => (await intentar(() => acciones.borrarCita(inicial.id!), "Cita eliminada")) && onCerrar()}
        >
          <Trash2 /> Eliminar cita
        </Button>
      )}
    </>
  );
}

function EditorMedicion({
  medicion,
  hoy,
  nacimiento,
  onCerrar,
  acciones,
}: {
  medicion: (Omit<Medicion, "id"> & { id?: string }) | null;
  hoy: string;
  nacimiento: string | null;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  return (
    <Dialog open={!!medicion} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent>
        {medicion && (
          <FormMedicion
            key={medicion.id ?? "nueva"}
            inicial={medicion}
            hoy={hoy}
            nacimiento={nacimiento}
            onCerrar={onCerrar}
            acciones={acciones}
          />
        )}
      </DialogContent>
    </Dialog>
  );
}

function FormMedicion({
  inicial,
  hoy,
  nacimiento,
  onCerrar,
  acciones,
}: {
  inicial: Omit<Medicion, "id"> & { id?: string };
  hoy: string;
  nacimiento: string | null;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [fecha, setFecha] = useState(inicial.fecha);
  const [peso, setPeso] = useState(inicial.pesoG ? String(inicial.pesoG / 1000).replace(".", ",") : "");
  const [talla, setTalla] = useState(inicial.tallaCm ? String(inicial.tallaCm).replace(".", ",") : "");
  const [cabeza, setCabeza] = useState(inicial.cabezaCm ? String(inicial.cabezaCm).replace(".", ",") : "");
  const [nota, setNota] = useState(inicial.nota);
  const num = (s: string) => (s.trim() ? Number(s.replace(",", ".")) : null);

  const guardar = async () => {
    const kg = num(peso);
    const datos = {
      id: inicial.id,
      fecha,
      pesoG: kg === null ? null : Math.round(kg * 1000),
      tallaCm: num(talla),
      cabezaCm: num(cabeza),
      nota,
    };
    if ([datos.pesoG, datos.tallaCm, datos.cabezaCm].some((x) => x !== null && Number.isNaN(x))) return toast.error("Revisa los números.");
    if (await intentar(() => acciones.guardarMedicion(datos), "Control guardado")) onCerrar();
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar control" : "Anotar control"}</DialogTitle>
        <DialogDescription>{nacimiento ? `Tenía ${edadEn(nacimiento, fecha)}.` : " "}</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="m-fecha">Fecha</Label>
        <Input id="m-fecha" type="date" max={hoy} min={nacimiento ?? undefined} value={fecha} onChange={(e) => setFecha(e.target.value)} />
      </div>
      <div className="grid grid-cols-3 gap-3">
        <div className="grid gap-1.5">
          <Label htmlFor="m-peso">Peso (kg)</Label>
          <Input id="m-peso" inputMode="decimal" placeholder="5,8" value={peso} onChange={(e) => setPeso(e.target.value)} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="m-talla">Talla (cm)</Label>
          <Input id="m-talla" inputMode="decimal" placeholder="60" value={talla} onChange={(e) => setTalla(e.target.value)} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="m-cabeza">Cabeza (cm)</Label>
          <Input id="m-cabeza" inputMode="decimal" placeholder="40" value={cabeza} onChange={(e) => setCabeza(e.target.value)} />
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="m-nota">Nota (opcional)</Label>
        <Input id="m-nota" maxLength={500} value={nota} onChange={(e) => setNota(e.target.value)} placeholder="Indicaciones del control…" />
      </div>
      <Button size="lg" onClick={guardar}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => (await intentar(() => acciones.borrarMedicion(inicial.id!), "Control eliminado")) && onCerrar()}
        >
          <Trash2 /> Eliminar
        </Button>
      )}
    </>
  );
}
