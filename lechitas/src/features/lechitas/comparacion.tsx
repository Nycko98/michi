"use client";

import { cn } from "@/lib/utils";
import type { Comparacion } from "@/domain/toma";

const hhmm = (min: number) => `${Math.floor(min / 60)}:${String(min % 60).padStart(2, "0")}`;

function Dif({ base, valor }: { base: number; valor: number }) {
  const d = base - valor;
  if (d === 0) return <span className="text-muted-foreground">igual</span>;
  return <span className={cn("font-black", d > 0 ? "text-ok" : "text-primary")}>{d > 0 ? `+${d}` : d} ml</span>;
}

/** "A esta hora": hoy vs ayer vs promedio de la semana, con gráfico de ml acumulados. */
export function ComparacionDia({ c, esHoy, meta }: { c: Comparacion; esHoy: boolean; meta: number }) {
  if (c.ayer === null && c.promedio === null) return null;
  const W = 340,
    H = 150,
    P = { l: 30, r: 8, t: 10, b: 20 };
  const limite = esHoy ? Math.floor(c.corte / 30) : 48; // la curva de hoy llega hasta ahora
  const max = Math.max(meta, ...c.curvas.hoy, ...(c.curvas.ayer ?? []), ...(c.curvas.promedio ?? [])) * 1.05;
  const x = (i: number) => P.l + (i / 48) * (W - P.l - P.r);
  const y = (v: number) => P.t + (1 - v / max) * (H - P.t - P.b);
  const linea = (vals: number[], hasta = 48) =>
    vals
      .slice(0, hasta + 1)
      .map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`)
      .join(" ");

  return (
    <div className="mt-3 rounded-2xl bg-muted p-3">
      <div className="mb-2 text-sm">
        <b className="block font-black">{esHoy ? `A esta hora (${hhmm(c.corte)})` : "Total del día"}</b>
        <span className="flex flex-wrap gap-x-3 gap-y-0.5">
          <span>
            {esHoy ? "Hoy" : "Ese día"} <b className="font-black">{c.hoy} ml</b>
          </span>
          {c.ayer !== null && (
            <span>
              vs {esHoy ? "ayer" : "día anterior"} {c.ayer} ml (<Dif base={c.hoy} valor={c.ayer} />)
            </span>
          )}
          {c.promedio !== null && (
            <span>
              vs promedio {c.diasPromedio} días {c.promedio} ml (<Dif base={c.hoy} valor={c.promedio} />)
            </span>
          )}
        </span>
      </div>
      <svg viewBox={`0 0 ${W} ${H}`} className="w-full" role="img" aria-label="Leche acumulada durante el día">
        {[0, 6, 12, 18, 24].map((h) => (
          <g key={h}>
            <line x1={x(h * 2)} x2={x(h * 2)} y1={P.t} y2={H - P.b} stroke="var(--border)" />
            <text x={x(h * 2)} y={H - 5} fontSize="10" textAnchor="middle" fill="var(--muted-foreground)">
              {h}h
            </text>
          </g>
        ))}
        <line x1={P.l} x2={W - P.r} y1={y(meta)} y2={y(meta)} stroke="var(--ok)" strokeDasharray="3 3" />
        <text x={P.l - 4} y={y(meta) + 3} fontSize="9" textAnchor="end" fill="var(--ok)">
          {meta}
        </text>
        {c.curvas.promedio && (
          <path d={linea(c.curvas.promedio)} fill="none" stroke="var(--muted-foreground)" strokeWidth="2" opacity="0.5" />
        )}
        {c.curvas.ayer && (
          <path d={linea(c.curvas.ayer)} fill="none" stroke="var(--foreground)" strokeWidth="2" strokeDasharray="5 4" opacity="0.6" />
        )}
        <path d={linea(c.curvas.hoy, limite)} fill="none" stroke="var(--primary)" strokeWidth="3" strokeLinejoin="round" />
        {esHoy && <circle cx={x(c.corte / 30)} cy={y(c.hoy)} r="4" fill="var(--primary)" />}
      </svg>
      <div className="mt-1 flex flex-wrap gap-3 text-xs text-muted-foreground">
        <span className="flex items-center gap-1">
          <span className="h-0.5 w-4 bg-primary" /> {esHoy ? "Hoy" : "Ese día"}
        </span>
        {c.curvas.ayer && (
          <span className="flex items-center gap-1">
            <span className="h-0.5 w-4 border-t-2 border-dashed border-foreground/60" /> {esHoy ? "Ayer" : "Día anterior"}
          </span>
        )}
        {c.curvas.promedio && (
          <span className="flex items-center gap-1">
            <span className="h-0.5 w-4 bg-muted-foreground/50" /> Promedio {c.diasPromedio} días
          </span>
        )}
      </div>
    </div>
  );
}
