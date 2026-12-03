"use client";

import { useCallback, useEffect, useState } from "react";
import { Bell, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { activarPush, desactivarPush, estadoPush, probarPush, type EstadoPush } from "@/infrastructure/push-navegador";

export function useAvisos() {
  const [estado, setEstado] = useState<EstadoPush | null>(null);
  const refrescar = useCallback(() => {
    estadoPush()
      .then(setEstado)
      .catch(() => setEstado("no-soportado"));
  }, []);
  useEffect(refrescar, [refrescar]);

  const activar = async () => {
    try {
      await activarPush();
      toast.success("Notificaciones activadas en este dispositivo");
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      refrescar();
    }
  };
  const desactivar = async () => {
    await desactivarPush().catch(() => {});
    refrescar();
  };
  const probar = async () => {
    try {
      await probarPush();
      toast.success("Notificación de prueba enviada");
    } catch (e) {
      toast.error((e as Error).message);
    }
  };
  return { estado, activar, desactivar, probar };
}

export const TEXTO_ESTADO: Record<EstadoPush, string> = {
  activo: "Activadas en este dispositivo.",
  inactivo: "Desactivadas en este dispositivo.",
  bloqueado: "Bloqueadas. Actívalas en Ajustes del teléfono → Notificaciones → Michi.",
  "instalar-primero": "En iPhone, primero agrega Michi a la pantalla de inicio (Compartir → Agregar a inicio) y ábrela desde ahí.",
  "no-soportado": "Este navegador no permite notificaciones.",
};

/** Aviso en la pantalla principal para activar las notificaciones. */
export function ActivarAvisos() {
  const { estado, activar } = useAvisos();
  const [oculto, setOculto] = useState(false);
  if (oculto || !estado || estado === "activo" || estado === "no-soportado") return null;

  return (
    <div className="mb-4 flex items-center gap-3 rounded-2xl border border-primary/40 bg-primary/10 p-3">
      <Bell className="size-7 shrink-0 text-primary" />
      <div className="flex-1 text-sm">
        <b className="block">Recibe avisos</b>
        {estado === "inactivo" ? "BioGaia, próxima toma y cuando el otro anota." : TEXTO_ESTADO[estado]}
      </div>
      {estado === "inactivo" && (
        <Button size="sm" onClick={activar}>
          Activar
        </Button>
      )}
      <button aria-label="Ahora no" className="cursor-pointer text-muted-foreground" onClick={() => setOculto(true)}>
        <X className="size-4" />
      </button>
    </div>
  );
}
