import { cn } from "@/lib/utils";
import { etiquetaSemana, sumarDias, totalMl, type Toma } from "@/domain/toma";

export function BarrasDias({
  dias,
  porDia,
  meta,
  seleccionado,
  onElegir,
  hoy,
}: {
  dias: string[];
  porDia: Map<string, Toma[]>;
  meta: number;
  seleccionado?: string;
  onElegir?: (dia: string) => void;
  hoy?: string;
}) {
  const etiqueta = (d: string) => (d === hoy ? "Hoy" : hoy && d === sumarDias(hoy, -1) ? "Ayer" : etiquetaSemana(d));
  const max = Math.max(meta * 1.2, ...dias.map((d) => totalMl(porDia.get(d))));
  return (
    <ul className="grid gap-0.5">
      {dias.map((d) => {
        const t = totalMl(porDia.get(d));
        const fila = (
          <>
            <span className={cn("font-extrabold whitespace-nowrap capitalize", d === seleccionado && "text-primary")}>
              {etiquetaSemana(d)}
            </span>
            <span className="relative h-4 rounded-full bg-muted">
              <span
                className={cn("block h-full rounded-full", t >= meta ? "bg-ok" : "bg-primary")}
                style={{ width: `${((t / max) * 100).toFixed(1)}%` }}
              />
              <span
                className="absolute -top-0.5 -bottom-0.5 w-0.5 bg-foreground/50"
                style={{ left: `${((meta / max) * 100).toFixed(1)}%` }}
              />
            </span>
            <span className="text-right font-extrabold whitespace-nowrap tabular-nums">{t || "–"}</span>
          </>
        );
        const cls = "grid w-full grid-cols-[4.5em_minmax(0,1fr)_3.6em] items-center gap-2 py-1.5 text-[15px]";
        return (
          <li key={d}>
            {onElegir ? (
              <button
                type="button"
                onClick={() => onElegir(d)}
                className={cn(cls, "cursor-pointer rounded-lg text-left hover:bg-muted/60")}
              >
                {fila}
              </button>
            ) : (
              <div className={cls}>{fila}</div>
            )}
          </li>
        );
      })}
    </ul>
  );
}
