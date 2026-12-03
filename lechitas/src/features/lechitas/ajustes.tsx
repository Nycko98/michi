"use client";

import { useEffect, useState } from "react";
import { LogOut, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import type { Bebe } from "@/domain/toma";
import { lechitasRepo as repo } from "@/application/use-lechitas";

type Props = {
  abierto: boolean;
  onCerrar: () => void;
  bebe: Bebe;
  miNombre: string;
  email: string;
  onMeta: (ml: number) => Promise<void>;
  onNombreCambiado: () => void;
  onSalir: () => void;
};

export function Ajustes(props: Props) {
  return (
    <Dialog open={props.abierto} onOpenChange={(o) => !o && props.onCerrar()}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto">{props.abierto && <Contenido {...props} />}</DialogContent>
    </Dialog>
  );
}

function Contenido({ bebe, miNombre, email, onMeta, onNombreCambiado, onSalir }: Props) {
  const [meta, setMeta] = useState(String(bebe.metaMl));
  const [nombre, setNombre] = useState(miNombre);
  const [invitaciones, setInvitaciones] = useState<string[]>([]);
  const [nuevo, setNuevo] = useState("");

  useEffect(() => {
    repo
      .invitaciones(bebe.id)
      .then(setInvitaciones)
      .catch(() => {});
  }, [bebe.id]);

  const guardarMeta = async () => {
    const n = Number(meta);
    if (!Number.isInteger(n) || n <= 0 || n > 3000) return toast.error("Meta entre 1 y 3000 ml.");
    try {
      await onMeta(n);
      toast.success(`Meta diaria: ${n} ml`);
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  const guardarNombre = async () => {
    try {
      await repo.cambiarMiNombre(bebe.id, nombre.trim());
      onNombreCambiado();
      toast.success("Nombre guardado");
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  const invitar = async () => {
    const e = nuevo.trim().toLowerCase();
    if (!/^\S+@\S+\.\S+$/.test(e)) return toast.error("Correo no válido.");
    try {
      await repo.invitar(bebe.id, e);
      setInvitaciones((xs) => [...xs, e]);
      setNuevo("");
      toast.success(`Invitación lista. ${e} entra con su correo.`);
    } catch (err) {
      toast.error((err as Error).message);
    }
  };

  const quitar = async (e: string) => {
    await repo.quitarInvitacion(bebe.id, e).catch(() => {});
    setInvitaciones((xs) => xs.filter((x) => x !== e));
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>Ajustes</DialogTitle>
        <DialogDescription>Sesión iniciada como {email}</DialogDescription>
      </DialogHeader>

      <div className="grid gap-1.5">
        <Label htmlFor="a-meta">Meta diaria de {bebe.nombre} (ml)</Label>
        <div className="flex gap-2">
          <Input id="a-meta" inputMode="numeric" value={meta} onChange={(e) => setMeta(e.target.value.replace(/\D/g, "").slice(0, 4))} />
          <Button onClick={guardarMeta}>Guardar</Button>
        </div>
      </div>

      <div className="grid gap-1.5">
        <Label htmlFor="a-nombre">Tu nombre (aparece en las tomas que anotas)</Label>
        <div className="flex gap-2">
          <Input id="a-nombre" value={nombre} maxLength={30} onChange={(e) => setNombre(e.target.value)} placeholder="Ej: Nico" />
          <Button onClick={guardarNombre}>Guardar</Button>
        </div>
      </div>

      <div className="grid gap-1.5">
        <Label htmlFor="a-inv">Invitar a alguien</Label>
        <div className="flex gap-2">
          <Input id="a-inv" type="email" value={nuevo} onChange={(e) => setNuevo(e.target.value)} placeholder="correo@ejemplo.com" />
          <Button onClick={invitar}>Invitar</Button>
        </div>
        {invitaciones.length > 0 && (
          <ul className="mt-1 grid gap-1 text-sm">
            {invitaciones.map((e) => (
              <li key={e} className="flex items-center gap-2 rounded-lg bg-muted px-3 py-1.5">
                <span className="flex-1 truncate">{e} · pendiente</span>
                <button className="cursor-pointer text-muted-foreground" aria-label={`Quitar invitación a ${e}`} onClick={() => quitar(e)}>
                  <X className="size-4" />
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>

      <Button variant="outline" onClick={onSalir}>
        <LogOut /> Cerrar sesión
      </Button>
    </>
  );
}
