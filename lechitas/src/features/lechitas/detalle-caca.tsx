"use client";

import { useState } from "react";
import { AlertTriangle, Phone } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { cn } from "@/lib/utils";
import { COLORES, CONSISTENCIAS, type Alerta, type DetalleCaca } from "@/domain/toma";

/** Pregunta cómo fue la caca (consistencia, color, mucosidad). Todo es opcional. */
export function DetalleCacaDialog({
  abierto,
  titulo,
  onCerrar,
  onGuardar,
}: {
  abierto: boolean;
  titulo: string;
  onCerrar: () => void;
  onGuardar: (d: DetalleCaca) => void;
}) {
  return (
    <Dialog open={abierto} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto">
        {abierto && <Formulario titulo={titulo} onGuardar={onGuardar} />}
      </DialogContent>
    </Dialog>
  );
}

function Formulario({ titulo, onGuardar }: { titulo: string; onGuardar: (d: DetalleCaca) => void }) {
  const [d, setD] = useState<DetalleCaca>({ consistencia: null, color: null, mucosidad: false });
  return (
    <>
      <DialogHeader>
        <DialogTitle>{titulo}</DialogTitle>
        <DialogDescription>¿Cómo fue? Puedes saltarte lo que no sepas.</DialogDescription>
      </DialogHeader>

      <div className="grid gap-2">
        <span className="text-sm font-bold text-muted-foreground">Consistencia</span>
        <div className="grid grid-cols-2 gap-2">
          {CONSISTENCIAS.map((c) => (
            <button
              key={c.id}
              onClick={() => setD({ ...d, consistencia: d.consistencia === c.id ? null : c.id })}
              className={cn(
                "h-11 cursor-pointer rounded-xl border text-sm font-extrabold",
                d.consistencia === c.id ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
              )}
            >
              {c.texto}
            </button>
          ))}
        </div>
      </div>

      <div className="grid gap-2">
        <span className="text-sm font-bold text-muted-foreground">Color</span>
        <div className="grid grid-cols-2 gap-2">
          {COLORES.map((c) => (
            <button
              key={c.id}
              onClick={() => setD({ ...d, color: d.color === c.id ? null : c.id })}
              className={cn(
                "flex h-11 cursor-pointer items-center gap-2 rounded-xl border px-3 text-left text-sm font-extrabold",
                d.color === c.id ? "border-primary ring-2 ring-primary" : "border-border bg-card",
              )}
            >
              <span className="size-5 shrink-0 rounded-full ring-1 ring-black/15" style={{ background: c.hex }} />
              {c.texto}
            </button>
          ))}
        </div>
      </div>

      <button
        role="switch"
        aria-checked={d.mucosidad}
        onClick={() => setD({ ...d, mucosidad: !d.mucosidad })}
        className={cn(
          "h-11 cursor-pointer rounded-xl border text-sm font-extrabold",
          d.mucosidad ? "border-primary bg-primary/10 text-primary" : "border-border bg-card text-muted-foreground",
        )}
      >
        {d.mucosidad ? "✓ Con mucosidad" : "¿Tenía mucosidad?"}
      </button>

      <Button size="lg" onClick={() => onGuardar(d)}>
        Guardar
      </Button>
      <Button variant="ghost" onClick={() => onGuardar({ consistencia: null, color: null, mucosidad: false })}>
        Guardar sin detalle
      </Button>
    </>
  );
}

/** Alerta tras anotar una caca con señales de cuidado. Orientativa, no reemplaza al pediatra. */
export function AlertaCaca({ alerta, onCerrar }: { alerta: Alerta | null; onCerrar: () => void }) {
  const urgente = alerta?.nivel === "urgente";
  return (
    <Dialog open={!!alerta} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent className={cn(urgente && "border-2 border-destructive")}>
        {alerta && (
          <>
            <DialogHeader>
              <DialogTitle className={cn("flex items-center gap-2", alerta.nivel === "atento" ? "text-foreground" : "text-destructive")}>
                <AlertTriangle className="size-6 shrink-0" />
                {alerta.titulo}
              </DialogTitle>
              <DialogDescription className="text-base text-foreground">{alerta.texto}</DialogDescription>
            </DialogHeader>
            {alerta.nivel !== "atento" && (
              <div className="grid min-w-0 gap-2">
                <Button asChild size="lg" variant={urgente ? "destructive" : "default"} className="h-auto min-h-14 py-3 whitespace-normal">
                  <a href="tel:6003607777">
                    <Phone /> Salud Responde · 600 360 7777
                  </a>
                </Button>
                <p className="text-sm text-muted-foreground">
                  Atienden médicos y enfermeras del MINSAL, 24 horas. Si está muy decaída, le cuesta respirar o no reacciona, llama al{" "}
                  <a href="tel:131" className="font-black text-destructive underline">
                    131 (SAMU)
                  </a>
                  .
                </p>
              </div>
            )}
            <p className="text-xs text-muted-foreground">
              Orientación general basada en guías pediátricas. No reemplaza la evaluación de su pediatra.
            </p>
            <Button variant="secondary" onClick={onCerrar}>
              Entendido
            </Button>
          </>
        )}
      </DialogContent>
    </Dialog>
  );
}
