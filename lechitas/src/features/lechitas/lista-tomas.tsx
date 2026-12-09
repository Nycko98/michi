"use client";

import { Pencil, Trash2 } from "lucide-react";
import { horaCorta, horaDe, totalMl, type Toma } from "@/domain/toma";

export function ListaTomas({
  tomas,
  tz,
  nombres,
  onEditar,
  onBorrar,
}: {
  tomas: Toma[];
  tz: string;
  nombres: Map<string, string>;
  onEditar: (t: Toma) => void;
  onBorrar: (t: Toma) => void;
}) {
  if (!tomas.length) return <p className="py-2 text-muted-foreground">Sin tomas anotadas este día.</p>;
  const total = totalMl(tomas);
  // La más reciente arriba.
  const ordenadas = [...tomas].sort((a, b) => b.tomadaEn.getTime() - a.tomadaEn.getTime());
  return (
    <ul>
      {ordenadas.map((t) => {
        const quien = t.registradoPor ? nombres.get(t.registradoPor) : undefined;
        return (
          <li key={t.id} className="flex items-center gap-2 border-b border-border py-1.5">
            <button
              type="button"
              onClick={() => onEditar(t)}
              className="flex min-h-10 flex-1 cursor-pointer items-center gap-2.5 rounded-lg text-left hover:bg-muted/60"
              aria-label={`Editar toma de las ${horaDe(t.tomadaEn, tz)}`}
            >
              <span className="w-16 font-extrabold tabular-nums whitespace-nowrap">
                {t.aprox ? "~" : ""}
                {horaCorta(horaDe(t.tomadaEn, tz))}
              </span>
              <span className="mr-auto font-black whitespace-nowrap">{t.ml} ml</span>
              {quien && <span className="truncate text-xs text-muted-foreground">{quien}</span>}
              <Pencil className="size-4 shrink-0 text-muted-foreground" />
            </button>
            <button
              type="button"
              onClick={() => onBorrar(t)}
              aria-label={`Borrar toma de las ${horaDe(t.tomadaEn, tz)}`}
              className="grid size-10 shrink-0 cursor-pointer place-items-center rounded-full text-muted-foreground hover:bg-muted"
            >
              <Trash2 className="size-4" />
            </button>
          </li>
        );
      })}
      <li className="flex items-center gap-2.5 py-2">
        <span className="w-16 font-extrabold">Total</span>
        <span className="mr-auto font-black">{total} ml</span>
        <span className="text-sm text-muted-foreground">
          {tomas.length} toma{tomas.length === 1 ? "" : "s"}
        </span>
      </li>
    </ul>
  );
}
