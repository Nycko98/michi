"use client";

import { useState } from "react";
import { Delete, Repeat } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";

const RAPIDOS = [30, 60, 90, 100, 120, 130];
const TECLAS = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "⌫"];

export function Teclado({
  hora,
  onHora,
  onAnotar,
  ocupado,
  ultimaMl,
}: {
  ultimaMl?: number;
  hora: string;
  onHora: (h: string) => void;
  onAnotar: (ml: number, aprox: boolean) => Promise<boolean>;
  ocupado: boolean;
}) {
  const [valor, setValor] = useState("");
  const [aprox, setAprox] = useState(false);
  const set = (v: string) => setValor(v.replace(/^0+/, "").slice(0, 4));

  const tecla = (k: string) => {
    if (k === "C") set("");
    else if (k === "⌫") set(valor.slice(0, -1));
    else set(valor + k);
  };

  const anotar = async () => {
    if (await onAnotar(Number(valor), aprox)) {
      setValor("");
      setAprox(false);
    }
  };

  return (
    <div className="flex flex-col gap-2.5">
      <div className="flex items-baseline justify-between rounded-2xl border border-border bg-card px-4 py-2.5">
        <b className="text-4xl font-black tabular-nums">{valor || "0"}</b>
        <span className="font-extrabold text-muted-foreground">ml</span>
      </div>
      <div className="flex flex-wrap gap-1.5">
        {RAPIDOS.map((n) => (
          <button
            key={n}
            type="button"
            onClick={() => set(String(n))}
            className="h-10 flex-[1_1_52px] cursor-pointer rounded-full border border-border bg-card text-[15px] font-extrabold active:scale-95"
          >
            {n}
          </button>
        ))}
      </div>
      <div className="grid grid-cols-3 gap-2">
        {TECLAS.map((k) => (
          <button
            key={k}
            type="button"
            aria-label={k === "⌫" ? "Borrar" : k === "C" ? "Limpiar" : k}
            onClick={() => tecla(k)}
            className="grid h-13 cursor-pointer place-items-center rounded-2xl border border-border bg-card text-2xl font-extrabold active:scale-95"
          >
            {k === "⌫" ? <Delete className="size-6" /> : k}
          </button>
        ))}
      </div>
      <div className="flex items-center gap-3">
        <Label htmlFor="hora">Hora</Label>
        <Input id="hora" type="time" value={hora} onChange={(e) => onHora(e.target.value)} className="flex-1" />
        <button
          type="button"
          role="switch"
          aria-checked={aprox}
          onClick={() => setAprox((a) => !a)}
          className={cn(
            "h-12 cursor-pointer rounded-xl border px-3 text-sm font-extrabold whitespace-nowrap",
            aprox ? "border-primary bg-primary/10 text-primary" : "border-border bg-card text-muted-foreground",
          )}
        >
          ~ Aprox
        </button>
      </div>
      {ultimaMl ? (
        <Button variant="secondary" disabled={ocupado} onClick={() => onAnotar(ultimaMl, false)}>
          <Repeat /> Repetir {ultimaMl} ml{hora ? ` a las ${hora.replace(/^0(\d)/, "$1")}` : ""}
        </Button>
      ) : null}
      <Button size="lg" className="h-14 rounded-2xl text-lg font-black" disabled={!Number(valor) || ocupado} onClick={anotar}>
        Anotar toma
      </Button>
    </div>
  );
}
