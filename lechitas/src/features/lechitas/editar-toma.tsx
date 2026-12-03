"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import { diaDe, horaDe, instanteDe, validarMl, type CambiosToma, type Toma } from "@/domain/toma";

type Props = {
  toma: Toma | null;
  tz: string;
  onCerrar: () => void;
  onGuardar: (id: string, c: CambiosToma) => Promise<void>;
};

export function EditarToma(props: Props) {
  return (
    <Dialog open={!!props.toma} onOpenChange={(o) => !o && props.onCerrar()}>
      <DialogContent>{props.toma && <Formulario key={props.toma.id} {...props} toma={props.toma} />}</DialogContent>
    </Dialog>
  );
}

function Formulario({ toma, tz, onCerrar, onGuardar }: Props & { toma: Toma }) {
  const [dia, setDia] = useState(() => diaDe(toma.tomadaEn, tz));
  const [hora, setHora] = useState(() => horaDe(toma.tomadaEn, tz));
  const [ml, setMl] = useState(String(toma.ml));
  const [aprox, setAprox] = useState(toma.aprox);
  const [error, setError] = useState<string | null>(null);
  const [guardando, setGuardando] = useState(false);

  const guardar = async () => {
    const n = Number(ml);
    const inv = validarMl(n);
    if (inv) return setError(inv);
    if (!dia || !hora) return setError("Indica día y hora.");
    setGuardando(true);
    try {
      await onGuardar(toma.id, { ml: n, aprox, tomadaEn: instanteDe(dia, hora, tz) });
      onCerrar();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setGuardando(false);
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>Editar toma</DialogTitle>
        <DialogDescription>Corrige la cantidad, la hora o márcala como aproximada.</DialogDescription>
      </DialogHeader>
      <div className="grid grid-cols-2 gap-3">
        <div className="col-span-2 grid gap-1.5">
          <Label htmlFor="e-ml">Cantidad (ml)</Label>
          <Input id="e-ml" inputMode="numeric" value={ml} onChange={(e) => setMl(e.target.value.replace(/\D/g, "").slice(0, 4))} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="e-dia">Día</Label>
          <Input id="e-dia" type="date" value={dia} onChange={(e) => setDia(e.target.value)} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="e-hora">Hora</Label>
          <Input id="e-hora" type="time" value={hora} onChange={(e) => setHora(e.target.value)} />
        </div>
        <button
          type="button"
          role="switch"
          aria-checked={aprox}
          onClick={() => setAprox((a) => !a)}
          className={cn(
            "col-span-2 h-12 cursor-pointer rounded-xl border text-sm font-extrabold",
            aprox ? "border-primary bg-primary/10 text-primary" : "border-border bg-card text-muted-foreground",
          )}
        >
          {aprox ? "~ Cantidad u hora aproximada" : "Marcar como aproximada"}
        </button>
      </div>
      {error && <p className="text-sm font-bold text-destructive">{error}</p>}
      <Button size="lg" onClick={guardar} disabled={guardando}>
        {guardando ? "Guardando…" : "Guardar cambios"}
      </Button>
    </>
  );
}
