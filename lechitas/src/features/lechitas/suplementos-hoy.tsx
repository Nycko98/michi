"use client";

import { useState } from "react";
import { Check, Pill, Undo2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { horaCorta, horaDe } from "@/domain/toma";
import type { Suplemento } from "@/application/ports";

/** Tarjetas de los suplementos diarios (BioGaia): marcar dado y ver quién lo dio. */
export function SuplementosHoy({
  suplementos,
  tz,
  ahoraHHMM,
  onDar,
  onDeshacer,
}: {
  suplementos: Suplemento[];
  tz: string;
  ahoraHHMM: string;
  onDar: (id: string) => Promise<void>;
  onDeshacer: (id: string) => Promise<void>;
}) {
  const [ocupado, setOcupado] = useState<string | null>(null);
  const activos = suplementos.filter((s) => s.activo);
  if (!activos.length) return null;

  const accion = async (id: string, fn: (id: string) => Promise<void>, ok?: string) => {
    setOcupado(id);
    try {
      await fn(id);
      if (ok) toast.success(ok);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(null);
    }
  };

  return (
    <div className="mb-4 grid gap-2">
      {activos.map((s) => {
        const dado = !!s.dadoEn;
        const toca = !dado && ahoraHHMM >= s.horaAviso;
        return (
          <div
            key={s.id}
            className={cn(
              "flex items-center gap-3 rounded-2xl border p-3",
              dado ? "border-ok/40 bg-ok/10" : toca ? "border-primary/50 bg-primary/10" : "border-border bg-card",
            )}
          >
            <span
              className={cn("grid size-10 shrink-0 place-items-center rounded-full", dado ? "bg-ok text-white" : "bg-muted text-primary")}
            >
              {dado ? <Check className="size-5" /> : <Pill className="size-5" />}
            </span>
            <div className="min-w-0 flex-1">
              <div className="font-black">
                {s.nombre}
                {s.dosis && <span className="font-bold text-muted-foreground"> · {s.dosis}</span>}
              </div>
              <div className="text-sm text-muted-foreground">
                {dado
                  ? `Dado${s.dadoPor ? ` por ${s.dadoPor}` : ""} a las ${horaCorta(horaDe(s.dadoEn!, tz))}`
                  : toca
                    ? `Toca ahora · entre ${horaCorta(s.horaAviso)} y ${horaCorta(s.horaLimite)}`
                    : `Hoy entre ${horaCorta(s.horaAviso)} y ${horaCorta(s.horaLimite)}`}
              </div>
            </div>
            {dado ? (
              <Button
                variant="ghost"
                size="icon"
                aria-label={`Deshacer ${s.nombre}`}
                disabled={ocupado === s.id}
                onClick={() => accion(s.id, onDeshacer)}
              >
                <Undo2 />
              </Button>
            ) : (
              <Button disabled={ocupado === s.id} onClick={() => accion(s.id, onDar, `${s.nombre} marcado ✓`)}>
                Dado
              </Button>
            )}
          </div>
        );
      })}
    </div>
  );
}
