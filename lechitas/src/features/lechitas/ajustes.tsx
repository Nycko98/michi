"use client";

import { useCallback, useEffect, useState } from "react";
import { KeyRound, LogOut, MonitorSmartphone, ScanFace, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { authRepo as auth, lechitasRepo as repo } from "@/application/use-lechitas";
import type { BebeFamilia, Passkey, SesionActiva, Yo } from "@/application/ports";

type Props = {
  abierto: boolean;
  onCerrar: () => void;
  bebe: BebeFamilia;
  yo: Yo;
  onMeta: (ml: number) => Promise<void>;
  onCambios: () => void;
  onSalir: () => void;
};

export function Ajustes(props: Props) {
  return (
    <Dialog open={props.abierto} onOpenChange={(o) => !o && props.onCerrar()}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto">{props.abierto && <Contenido {...props} />}</DialogContent>
    </Dialog>
  );
}

const fecha = (iso: string) =>
  new Date(iso).toLocaleString("es-CL", {
    day: "numeric",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
    timeZone: "America/Santiago",
  });

function Contenido({ bebe, yo, onMeta, onCambios, onSalir }: Props) {
  const [meta, setMeta] = useState(String(bebe.metaMl));
  const [nombre, setNombre] = useState(yo.nombre);
  const [passkeys, setPasskeys] = useState<Passkey[]>([]);
  const [sesiones, setSesiones] = useState<SesionActiva[]>([]);
  const [pass, setPass] = useState({ actual: "", nueva: "" });

  const cargar = useCallback(() => {
    auth
      .passkeys()
      .then(setPasskeys)
      .catch(() => {});
    auth
      .sesiones()
      .then(setSesiones)
      .catch(() => {});
  }, []);
  useEffect(cargar, [cargar]);

  const intentar = async (fn: () => Promise<unknown>, ok: string) => {
    try {
      await fn();
      toast.success(ok);
      return true;
    } catch (e) {
      const m = (e as Error).message;
      if (m !== "Se canceló.") toast.error(m);
      return false;
    }
  };

  const guardarMeta = () => {
    const n = Number(meta);
    if (!Number.isInteger(n) || n <= 0 || n > 3000) return toast.error("Meta entre 1 y 3000 ml.");
    intentar(() => onMeta(n), `Meta diaria: ${n} ml`);
  };

  const guardarNombre = async () => {
    if (await intentar(() => repo.cambiarMiNombre(nombre.trim()), "Nombre guardado")) onCambios();
  };

  const activarFace = async () => {
    if (await intentar(() => auth.registrarPasskey(), "Face ID activado en este dispositivo")) {
      cargar();
      onCambios();
    }
  };

  const quitarPasskey = async (p: Passkey) => {
    if (await intentar(() => auth.borrarPasskey(p.id), "Passkey eliminada")) {
      cargar();
      onCambios();
    }
  };

  const cerrarSesion = async (s: SesionActiva) => {
    if (s.actual) return onSalir();
    if (await intentar(() => auth.cerrarSesion(s.id), "Sesión cerrada")) cargar();
  };

  const cambiarPass = async () => {
    if (pass.nueva.length < 8) return toast.error("La nueva contraseña debe tener al menos 8 caracteres.");
    if (await intentar(() => auth.cambiarPassword(pass.actual, pass.nueva), "Contraseña cambiada. Se cerraron tus otras sesiones.")) {
      setPass({ actual: "", nueva: "" });
      cargar();
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>Ajustes</DialogTitle>
        <DialogDescription>
          Usuario: <b>{yo.usuario}</b>
        </DialogDescription>
      </DialogHeader>

      <Seccion titulo="Meta diaria">
        <div className="flex gap-2">
          <Input
            aria-label={`Meta diaria de ${bebe.nombre} en ml`}
            inputMode="numeric"
            value={meta}
            onChange={(e) => setMeta(e.target.value.replace(/\D/g, "").slice(0, 4))}
          />
          <Button onClick={guardarMeta}>Guardar</Button>
        </div>
      </Seccion>

      <Seccion titulo="Tu nombre (aparece en las tomas que anotas)">
        <div className="flex gap-2">
          <Input aria-label="Tu nombre" value={nombre} maxLength={30} onChange={(e) => setNombre(e.target.value)} />
          <Button onClick={guardarNombre}>Guardar</Button>
        </div>
      </Seccion>

      <Seccion titulo="Face ID / passkeys">
        <ul className="grid gap-1.5">
          {passkeys.map((p) => (
            <Fila
              key={p.id}
              icono={<ScanFace className="size-5" />}
              titulo={p.nombre}
              detalle={`Creada ${fecha(p.creada)}${p.ultimo_uso ? ` · usada ${fecha(p.ultimo_uso)}` : ""}`}
            >
              <BotonIcono etiqueta={`Eliminar passkey ${p.nombre}`} onClick={() => quitarPasskey(p)} />
            </Fila>
          ))}
          {!passkeys.length && <li className="text-sm text-muted-foreground">Todavía no tienes Face ID activado.</li>}
        </ul>
        <Button variant="secondary" onClick={activarFace}>
          <ScanFace /> Activar Face ID en este dispositivo
        </Button>
      </Seccion>

      <Seccion titulo="Sesiones abiertas">
        <ul className="grid gap-1.5">
          {sesiones.map((s) => (
            <Fila
              key={s.id}
              icono={<MonitorSmartphone className="size-5" />}
              titulo={`${s.dispositivo || "Dispositivo"}${s.actual ? " · este" : ""}`}
              detalle={`${s.metodo} · activa ${fecha(s.ultimo_uso)}`}
            >
              <Button size="sm" variant="ghost" onClick={() => cerrarSesion(s)}>
                Cerrar
              </Button>
            </Fila>
          ))}
        </ul>
      </Seccion>

      <Seccion titulo="Cambiar contraseña">
        <Input
          type="password"
          autoComplete="current-password"
          placeholder="Contraseña actual"
          value={pass.actual}
          onChange={(e) => setPass({ ...pass, actual: e.target.value })}
        />
        <Input
          type="password"
          autoComplete="new-password"
          placeholder="Nueva (mín. 8 caracteres)"
          value={pass.nueva}
          onChange={(e) => setPass({ ...pass, nueva: e.target.value })}
        />
        <Button variant="secondary" onClick={cambiarPass} disabled={!pass.actual || !pass.nueva}>
          <KeyRound /> Cambiar contraseña
        </Button>
      </Seccion>

      <Button variant="outline" onClick={onSalir}>
        <LogOut /> Cerrar sesión
      </Button>
    </>
  );
}

function Seccion({ titulo, children }: { titulo: string; children: React.ReactNode }) {
  return (
    <section className="grid gap-2">
      <Label>{titulo}</Label>
      {children}
    </section>
  );
}

function Fila({
  icono,
  titulo,
  detalle,
  children,
}: {
  icono: React.ReactNode;
  titulo: string;
  detalle: string;
  children: React.ReactNode;
}) {
  return (
    <li className="flex items-center gap-3 rounded-xl bg-muted px-3 py-2">
      <span className="text-muted-foreground">{icono}</span>
      <div className="min-w-0 flex-1">
        <div className="truncate text-sm font-extrabold">{titulo}</div>
        <div className="truncate text-xs text-muted-foreground">{detalle}</div>
      </div>
      {children}
    </li>
  );
}

function BotonIcono({ etiqueta, onClick }: { etiqueta: string; onClick: () => void }) {
  return (
    <button
      aria-label={etiqueta}
      onClick={onClick}
      className="grid size-9 cursor-pointer place-items-center rounded-full text-muted-foreground hover:bg-background"
    >
      <Trash2 className="size-4" />
    </button>
  );
}
