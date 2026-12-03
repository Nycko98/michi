"use client";

import { useState } from "react";
import { ScanFace, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { authRepo as auth } from "@/application/use-lechitas";

/** Aviso para crear la passkey (Face ID) cuando la cuenta todavía no tiene una. */
export function ActivarFaceId({ onListo }: { onListo: () => void }) {
  const [oculto, setOculto] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  if (oculto) return null;

  const activar = async () => {
    setOcupado(true);
    try {
      await auth.registrarPasskey();
      toast.success("Face ID activado. La próxima vez entras con un toque.");
      onListo();
    } catch (e) {
      const m = (e as Error).message;
      if (m !== "Se canceló.") toast.error(m);
    } finally {
      setOcupado(false);
    }
  };

  return (
    <div className="mb-4 flex items-center gap-3 rounded-2xl border border-primary/40 bg-primary/10 p-3">
      <ScanFace className="size-8 shrink-0 text-primary" />
      <div className="flex-1 text-sm">
        <b className="block">Activa Face ID</b>
        Entra con un toque, sin escribir la contraseña.
      </div>
      <Button size="sm" onClick={activar} disabled={ocupado}>
        {ocupado ? "…" : "Activar"}
      </Button>
      <button aria-label="Ahora no" className="cursor-pointer text-muted-foreground" onClick={() => setOculto(true)}>
        <X className="size-4" />
      </button>
    </div>
  );
}
