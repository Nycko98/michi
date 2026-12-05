"use client";

import { useMemo, useState } from "react";
import { ChevronLeft, ChevronRight, Copy } from "lucide-react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { etiquetaCorta, mesDeVida, reporte, semanaDe, totalMl, type Toma } from "@/domain/toma";
import { BarrasDias } from "./barras-dias";

export function Reportes({
  hoy,
  porDia,
  meta,
  nacimiento,
  nombre,
}: {
  hoy: string;
  porDia: Map<string, Toma[]>;
  meta: number;
  nacimiento: string | null;
  nombre: string;
}) {
  const [modo, setModo] = useState<"semana" | "mes">("semana");
  const [offset, setOffset] = useState(0);
  const periodo = useMemo(
    () => (modo === "mes" && nacimiento ? mesDeVida(hoy, nacimiento, offset) : semanaDe(hoy, offset)),
    [modo, hoy, nacimiento, offset],
  );
  const r = useMemo(() => reporte(periodo, porDia, meta, hoy), [periodo, porDia, meta, hoy]);
  const [copiado, setCopiado] = useState<string | null>(null);

  const copiar = async () => {
    const txt = [
      `Lechitas de ${nombre} — ${periodo.titulo}`,
      r.diasConRegistro
        ? `Promedio diario: ${r.promedio} ml · Días con meta (${meta} ml): ${r.diasConMeta} de ${r.diasConRegistro} · Total: ${r.total} ml · Tomas: ${r.tomas} (${r.mlPorToma} ml promedio)`
        : "Sin tomas anotadas.",
      ...periodo.dias
        .filter((d) => d < hoy && porDia.get(d)?.length)
        .map((d) => `${etiquetaCorta(d)}: ${totalMl(porDia.get(d))} ml (${porDia.get(d)!.length} tomas)`),
    ].join("\n");
    try {
      await navigator.clipboard.writeText(txt);
      setCopiado("Copiado");
    } catch {
      setCopiado("No se pudo copiar");
    }
    setTimeout(() => setCopiado(null), 2000);
  };

  const stats: [string, string][] = r.diasConRegistro
    ? [
        [`${r.promedio} ml`, "promedio por día"],
        [`${r.diasConMeta} de ${r.diasConRegistro}`, `días con meta de ${meta} ml`],
        [`${r.total.toLocaleString("es-CL")} ml`, "total del periodo"],
        [`${r.tomas}`, `tomas (${r.mlPorToma} ml c/u en promedio)`],
        [`${r.max!.ml} ml`, `día más alto: ${etiquetaCorta(r.max!.dia)}`],
        [`${r.min!.ml} ml`, `día más bajo: ${etiquetaCorta(r.min!.dia)}`],
      ]
    : [];

  return (
    <section className="mt-7 border-t-2 border-border pt-5">
      <div className="mb-3.5 flex flex-wrap items-center gap-x-3.5 gap-y-2.5">
        <h2 className="mr-auto text-xl font-black">Reportes</h2>
        <div className="flex rounded-full bg-muted p-0.5" role="tablist">
          {(["semana", "mes"] as const).map((m) => (
            <button
              key={m}
              role="tab"
              aria-selected={modo === m}
              disabled={m === "mes" && !nacimiento}
              onClick={() => {
                setModo(m);
                setOffset(0);
              }}
              className={cn(
                "h-9 cursor-pointer rounded-full px-3.5 text-[15px] font-extrabold",
                modo === m && "bg-primary text-primary-foreground",
              )}
            >
              {m === "semana" ? "Semana" : "Mes de vida"}
            </button>
          ))}
        </div>
      </div>
      <div className="mb-3 flex items-center gap-1.5">
        <Button
          variant="secondary"
          size="icon"
          className="rounded-full"
          aria-label="Periodo anterior"
          onClick={() => setOffset((o) => o - 1)}
        >
          <ChevronLeft />
        </Button>
        <div className="flex-1 text-center text-sm font-extrabold">{periodo.titulo}</div>
        <Button
          variant="secondary"
          size="icon"
          className="rounded-full"
          aria-label="Periodo siguiente"
          disabled={offset >= 0}
          onClick={() => setOffset((o) => Math.min(0, o + 1))}
        >
          <ChevronRight />
        </Button>
      </div>
      {stats.length ? (
        <div className="mb-3.5 grid grid-cols-[repeat(auto-fit,minmax(140px,1fr))] gap-2.5">
          {stats.map(([b, s]) => (
            <div key={s} className="rounded-2xl bg-muted px-3.5 py-3">
              <b className="block text-2xl leading-tight font-black whitespace-nowrap">{b}</b>
              <span className="text-sm font-bold text-muted-foreground">{s}</span>
            </div>
          ))}
        </div>
      ) : (
        <p className="py-2 text-muted-foreground">Sin tomas anotadas en este periodo.</p>
      )}
      {periodo.dias.includes(hoy) && <p className="mb-1 text-xs text-muted-foreground">No incluye hoy, porque el día aún no termina.</p>}
      <BarrasDias dias={periodo.dias.filter((d) => d < hoy).reverse()} porDia={porDia} meta={meta} hoy={hoy} />
      <Button variant="secondary" className="mt-3 rounded-full" onClick={copiar}>
        <Copy /> {copiado ?? "Copiar reporte"}
      </Button>
    </section>
  );
}
