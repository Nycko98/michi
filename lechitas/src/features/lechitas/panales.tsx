"use client";

import { useState } from "react";
import { AlertTriangle, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import {
  COLORES,
  CONSISTENCIAS,
  conteoPanales,
  diarreasDelDia,
  etiquetaSemana,
  evaluarCaca,
  horaCorta,
  horaDe,
  instanteDe,
  sumarDias,
  type Alerta,
  type DetalleCaca,
  type Panal,
  type TipoPanal,
} from "@/domain/toma";
import { AlertaCaca, DetalleCacaDialog } from "./detalle-caca";

const SIN_DETALLE: DetalleCaca = { consistencia: null, color: null, mucosidad: false };

function resumenCaca(p: Panal) {
  if (p.tipo === "pipi") return "";
  return [
    CONSISTENCIAS.find((c) => c.id === p.consistencia)?.texto,
    COLORES.find((c) => c.id === p.color)?.texto.split(" /")[0],
    p.mucosidad && "mucosidad",
  ]
    .filter(Boolean)
    .join(" · ");
}

const TIPOS: { tipo: TipoPanal; emoji: string; texto: string }[] = [
  { tipo: "pipi", emoji: "💧", texto: "Pipí" },
  { tipo: "caca", emoji: "💩", texto: "Caca" },
  { tipo: "ambos", emoji: "💧💩", texto: "Ambos" },
];
const nombreTipo = (t: TipoPanal) => TIPOS.find((x) => x.tipo === t)!;

export function Panales({
  hoy,
  ahoraHHMM,
  tz,
  porDia,
  nombres,
  onAnotar,
  onBorrar,
  onRestaurar,
}: {
  hoy: string;
  ahoraHHMM: string;
  tz: string;
  porDia: Map<string, Panal[]>;
  nombres: Map<string, string>;
  onAnotar: (en: Date, tipo: TipoPanal, detalle: DetalleCaca) => Promise<void>;
  onBorrar: (p: Panal) => Promise<void>;
  onRestaurar: (p: Panal) => Promise<void>;
}) {
  const [horaManual, setHoraManual] = useState<string | null>(null);
  const hora = horaManual ?? ahoraHHMM;
  const [ocupado, setOcupado] = useState(false);
  const [preguntando, setPreguntando] = useState<TipoPanal | null>(null);
  const [alerta, setAlerta] = useState<Alerta | null>(null);
  const deHoy = porDia.get(hoy) ?? [];
  const c = conteoPanales(deHoy);
  const dias = Array.from({ length: 7 }, (_, i) => sumarDias(hoy, -i));

  const anotar = async (tipo: TipoPanal, detalle: DetalleCaca = SIN_DETALLE) => {
    setPreguntando(null);
    setOcupado(true);
    try {
      await onAnotar(instanteDe(hoy, hora, tz), tipo, detalle);
      setHoraManual(null);
      const a = tipo !== "pipi" ? evaluarCaca(detalle, diarreasDelDia(deHoy) + (detalle.consistencia === "liquida" ? 1 : 0)) : null;
      if (a) setAlerta(a);
      else toast.success(`${nombreTipo(tipo).texto} anotado a las ${horaCorta(hora)}`);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async (p: Panal) => {
    try {
      await onBorrar(p);
      toast(`Borrado: ${nombreTipo(p.tipo).texto} de las ${horaCorta(horaDe(p.cambiadoEn, tz))}`, {
        duration: 6000,
        action: { label: "Deshacer", onClick: () => onRestaurar(p).catch((e) => toast.error((e as Error).message)) },
      });
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <div className="grid gap-5">
      <section className="grid gap-4 rounded-[28px] bg-muted p-4 md:p-7">
        <div className="grid grid-cols-3 gap-2 text-center">
          {[
            ["Pañales hoy", c.total],
            ["Con pipí", c.pipi],
            ["Con caca", c.caca],
          ].map(([t, n]) => (
            <div key={t} className="rounded-2xl bg-card p-3">
              <b className="block text-3xl font-black tabular-nums">{n}</b>
              <span className="text-xs font-bold text-muted-foreground">{t}</span>
            </div>
          ))}
        </div>
        <div className="grid grid-cols-3 gap-2">
          {TIPOS.map((t) => (
            <button
              key={t.tipo}
              disabled={ocupado}
              onClick={() => (t.tipo === "pipi" ? anotar("pipi") : setPreguntando(t.tipo))}
              className="grid h-24 cursor-pointer place-items-center rounded-2xl border border-border bg-card font-black active:scale-95 disabled:opacity-50"
            >
              <span className="text-3xl">{t.emoji}</span>
              {t.texto}
            </button>
          ))}
        </div>
        <div className="flex items-center gap-2">
          <Label htmlFor="hora-panal">Hora</Label>
          <Input id="hora-panal" type="time" value={hora} onChange={(e) => setHoraManual(e.target.value)} className="flex-1" />
        </div>
      </section>

      <div className="grid gap-5 md:grid-cols-2">
        <section>
          <h2 className="mb-2 text-xl font-black">Cambios de hoy</h2>
          {deHoy.length ? (
            <ul>
              {[...deHoy].reverse().map((p) => {
                const quien = p.registradoPor ? nombres.get(p.registradoPor) : undefined;
                return (
                  <li key={p.id} className="flex items-center gap-2.5 border-b border-border py-2">
                    <span className="w-14 font-extrabold tabular-nums">{horaCorta(horaDe(p.cambiadoEn, tz))}</span>
                    <span className="mr-auto min-w-0">
                      <span className="flex items-center gap-1.5 font-black">
                        {nombreTipo(p.tipo).emoji} {nombreTipo(p.tipo).texto}
                        {p.color && (
                          <span
                            className="size-3.5 rounded-full ring-1 ring-black/15"
                            style={{ background: COLORES.find((c) => c.id === p.color)?.hex }}
                          />
                        )}
                        {evaluarCaca(p) && evaluarCaca(p)!.nivel !== "atento" && (
                          <button
                            aria-label="Ver alerta"
                            onClick={() => setAlerta(evaluarCaca(p))}
                            className="cursor-pointer text-destructive"
                          >
                            <AlertTriangle className="size-4" />
                          </button>
                        )}
                      </span>
                      {resumenCaca(p) && <span className="block truncate text-xs text-muted-foreground">{resumenCaca(p)}</span>}
                    </span>
                    {quien && <span className="text-xs text-muted-foreground">{quien}</span>}
                    <button
                      aria-label="Borrar"
                      onClick={() => borrar(p)}
                      className="grid size-10 cursor-pointer place-items-center rounded-full text-muted-foreground hover:bg-muted"
                    >
                      <Trash2 className="size-4" />
                    </button>
                  </li>
                );
              })}
            </ul>
          ) : (
            <p className="py-2 text-muted-foreground">Sin cambios anotados hoy.</p>
          )}
        </section>
        <section>
          <h2 className="mb-2 text-xl font-black">Últimos días</h2>
          <ul>
            {dias.map((d) => {
              const k = conteoPanales(porDia.get(d));
              return (
                <li key={d} className="grid grid-cols-[4.5em_1fr_1fr_1fr] items-center gap-2 border-b border-border py-2 text-[15px]">
                  <span className={cn("font-extrabold capitalize", d === hoy && "text-primary")}>
                    {d === hoy ? "Hoy" : d === sumarDias(hoy, -1) ? "Ayer" : etiquetaSemana(d)}
                  </span>
                  <span className="font-black tabular-nums">
                    {k.total} {k.total === 1 ? "pañal" : "pañales"}
                  </span>
                  <span className="tabular-nums">💧 {k.pipi}</span>
                  <span className="tabular-nums">💩 {k.caca}</span>
                </li>
              );
            })}
          </ul>
        </section>
      </div>

      <DetalleCacaDialog
        abierto={!!preguntando}
        titulo={preguntando === "ambos" ? "Pipí y caca" : "Caca"}
        onCerrar={() => setPreguntando(null)}
        onGuardar={(d) => preguntando && anotar(preguntando, d)}
      />
      <AlertaCaca alerta={alerta} onCerrar={() => setAlerta(null)} />
    </div>
  );
}
