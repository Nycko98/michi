"use client";

import { useCallback, useEffect, useState } from "react";
import { Bell, KeyRound, LogOut, MonitorSmartphone, Pill, Plus, ScanFace, Trash2 } from "lucide-react";
import { useAvisos, TEXTO_ESTADO } from "./avisos";
import { SelectorTema } from "./tema";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { authRepo as auth, lechitasRepo as repo } from "@/application/use-lechitas";
import type { BebeFamilia, DatosSuplemento, Passkey, SesionActiva, Suplemento, Yo } from "@/application/ports";

type Props = {
  abierto: boolean;
  onCerrar: () => void;
  bebe: BebeFamilia;
  bebes: BebeFamilia[];
  onCambiarBebe: (b: BebeFamilia) => void;
  onCrearBebe: (nombre: string, nacimiento: string | null) => Promise<BebeFamilia>;
  yo: Yo;
  onMeta: (ml: number) => Promise<void>;
  onAvisoHoras: (h: number) => Promise<void>;
  onAvisoTurno: (n: number) => Promise<void>;
  onResumenHora: (h: number | null) => Promise<void>;
  suplementos: Suplemento[];
  onGuardarSuplemento: (s: DatosSuplemento) => Promise<void>;
  onBorrarSuplemento: (id: string) => Promise<void>;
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

function Contenido({
  bebe,
  bebes,
  onCambiarBebe,
  onCrearBebe,
  yo,
  onMeta,
  onAvisoHoras,
  onAvisoTurno,
  onResumenHora,
  suplementos,
  onGuardarSuplemento,
  onBorrarSuplemento,
  onCambios,
  onSalir,
}: Props) {
  const avisos = useAvisos();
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


  const otros = bebe.miembros.filter((m) => m.id !== yo.id);
  const [reset, setReset] = useState({ objetivoId: "", nueva: "" });
  const restablecer = async () => {
    try {
      await auth.restablecerPassword(reset.objetivoId, reset.nueva);
      const quien = otros.find((o) => o.id === reset.objetivoId)?.nombre ?? "El miembro";
      toast.success(`Contraseña de ${quien} restablecida. Dásela para que entre y la cambie.`);
      setReset({ objetivoId: "", nueva: "" });
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "No se pudo restablecer.");
    }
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

      <Seccion titulo="Bebés">
        <div className="grid gap-1.5">
          {bebes.map((b) => {
            const activo = b.id === bebe.id;
            return (
              <button
                key={b.id}
                onClick={() => onCambiarBebe(b)}
                className={`flex items-center justify-between rounded-xl border px-3 py-2 text-left ${activo ? "border-primary" : "border-border"}`}
              >
                <span className="font-semibold">{b.nombre}</span>
                {activo && <span className="text-xs font-bold text-primary">Activo</span>}
              </button>
            );
          })}
          <Button
            variant="secondary"
            className="justify-start gap-2"
            onClick={() => {
              const nombre = window.prompt("Nombre del bebé")?.trim();
              if (!nombre) return;
              void onCrearBebe(nombre, null).then(
                () => toast.success(`${nombre} agregado`),
                () => toast.error("No se pudo crear el bebé."),
              );
            }}
          >
            <Plus className="size-4" /> Agregar bebé
          </Button>
        </div>
      </Seccion>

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

      <Seccion titulo="Tema (solo en este dispositivo)">
        <SelectorTema />
      </Seccion>

      <Seccion titulo="Notificaciones">
        <p className="text-sm text-muted-foreground">{avisos.estado ? TEXTO_ESTADO[avisos.estado] : "Revisando…"}</p>
        {avisos.estado === "inactivo" && (
          <Button variant="secondary" onClick={avisos.activar}>
            <Bell /> Activar en este dispositivo
          </Button>
        )}
        {avisos.estado === "activo" && (
          <div className="flex gap-2">
            <Button variant="secondary" className="flex-1" onClick={avisos.probar}>
              Enviar prueba
            </Button>
            <Button variant="ghost" onClick={avisos.desactivar}>
              Desactivar
            </Button>
          </div>
        )}
      </Seccion>

      <Seccion titulo="Avisar si pasan sin tomas">
        <div className="flex flex-wrap gap-1.5">
          {[0, 2, 2.5, 3, 3.5, 4].map((h) => (
            <button
              key={h}
              onClick={() =>
                intentar(() => onAvisoHoras(h), h ? `Aviso a las ${String(h).replace(".", ",")} h` : "Aviso de tomas desactivado")
              }
              className={`h-10 flex-1 cursor-pointer rounded-full border text-sm font-extrabold ${
                bebe.avisoTomasHoras === h ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card"
              }`}
            >
              {h ? `${String(h).replace(".", ",")} h` : "No"}
            </button>
          ))}
        </div>
      </Seccion>

      <Seccion titulo="Resumen del día (aviso a los dos)">
        <div className="flex flex-wrap gap-1.5">
          {[null, 20, 21, 22, 23].map((h) => (
            <button
              key={h ?? "no"}
              onClick={() => intentar(() => onResumenHora(h), h === null ? "Resumen diario desactivado" : `Resumen todos los días a las ${h}:00`)}
              className={`h-10 flex-1 cursor-pointer rounded-full border text-sm font-extrabold ${
                bebe.resumenHora === h ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card"
              }`}
            >
              {h === null ? "No" : `${h}:00`}
            </button>
          ))}
        </div>
      </Seccion>

      <Seccion titulo="Avisar a quien lleva menos (tomas o pañales del día)">
        <div className="flex flex-wrap gap-1.5">
          {[0, 2, 3, 4, 5].map((n) => (
            <button
              key={n}
              onClick={() => intentar(() => onAvisoTurno(n), n ? `Aviso al llevar ${n} de diferencia` : "Aviso de turnos desactivado")}
              className={`h-10 flex-1 cursor-pointer rounded-full border text-sm font-extrabold ${
                bebe.avisoTurno === n ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card"
              }`}
            >
              {n ? `${n} más` : "No"}
            </button>
          ))}
        </div>
        <p className="text-xs text-muted-foreground">
          Cuando uno anota {bebe.avisoTurno || "X"} tomas o pañales más que el otro en el día, al otro le llega un aviso.
        </p>
      </Seccion>

      <Seccion titulo="Suplementos y medicamentos diarios">
        <ul className="grid gap-2">
          {suplementos.map((s) => (
            <EditorSuplemento key={s.id} inicial={s} onGuardar={onGuardarSuplemento} onBorrar={() => onBorrarSuplemento(s.id)} />
          ))}
        </ul>
        <NuevoSuplemento onGuardar={onGuardarSuplemento} />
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

      {otros.length > 0 && (
        <Seccion titulo="Restablecer la contraseña de la familia">
          <p className="text-sm text-muted-foreground">
            Si alguien olvidó su contraseña, fíjale una nueva y pásasela. Después puede cambiarla desde sus ajustes.
          </p>
          <select
            aria-label="Miembro"
            className="h-10 rounded-md border border-border bg-card px-3 text-sm"
            value={reset.objetivoId}
            onChange={(e) => setReset({ ...reset, objetivoId: e.target.value })}
          >
            <option value="">¿A quién?</option>
            {otros.map((m) => (
              <option key={m.id} value={m.id}>
                {m.nombre}
              </option>
            ))}
          </select>
          <Input
            type="text"
            autoComplete="off"
            placeholder="Nueva contraseña (mín. 8 caracteres)"
            value={reset.nueva}
            onChange={(e) => setReset({ ...reset, nueva: e.target.value })}
          />
          <Button variant="secondary" onClick={restablecer} disabled={!reset.objetivoId || reset.nueva.length < 8}>
            <KeyRound /> Restablecer contraseña
          </Button>
        </Seccion>
      )}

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

function CamposSuplemento({ d, set }: { d: DatosSuplemento; set: (d: DatosSuplemento) => void }) {
  return (
    <div className="grid grid-cols-2 gap-3">
      <Input
        aria-label="Nombre"
        placeholder="Nombre"
        value={d.nombre}
        maxLength={40}
        onChange={(e) => set({ ...d, nombre: e.target.value })}
      />
      <Input
        aria-label="Dosis"
        placeholder="Dosis (ej: 5 gotas)"
        value={d.dosis}
        maxLength={60}
        onChange={(e) => set({ ...d, dosis: e.target.value })}
      />
      <label className="grid gap-1 text-xs font-bold text-muted-foreground">
        Aviso
        <Input type="time" value={d.horaAviso} onChange={(e) => set({ ...d, horaAviso: e.target.value })} />
      </label>
      <label className="grid gap-1 text-xs font-bold text-muted-foreground">
        Recordar de nuevo
        <Input type="time" value={d.horaLimite} onChange={(e) => set({ ...d, horaLimite: e.target.value })} />
      </label>
    </div>
  );
}

function EditorSuplemento({
  inicial,
  onGuardar,
  onBorrar,
}: {
  inicial: Suplemento;
  onGuardar: (s: DatosSuplemento) => Promise<void>;
  onBorrar: () => Promise<void>;
}) {
  const [abierto, setAbierto] = useState(false);
  const [d, setD] = useState<DatosSuplemento>({
    id: inicial.id,
    nombre: inicial.nombre,
    dosis: inicial.dosis,
    horaAviso: inicial.horaAviso,
    horaLimite: inicial.horaLimite,
    activo: inicial.activo,
  });
  const guardar = async (cambios: Partial<DatosSuplemento> = {}) => {
    try {
      await onGuardar({ ...d, ...cambios });
      toast.success("Guardado");
      setAbierto(false);
    } catch (e) {
      toast.error((e as Error).message);
    }
  };
  return (
    <li className="grid gap-2 rounded-xl bg-muted px-3 py-2">
      <div className="flex items-center gap-3">
        <Pill className="size-5 text-muted-foreground" />
        <button className="min-w-0 flex-1 cursor-pointer text-left" onClick={() => setAbierto((a) => !a)}>
          <div className="truncate text-sm font-extrabold">
            {inicial.nombre}
            {inicial.dosis && <span className="font-bold text-muted-foreground"> · {inicial.dosis}</span>}
          </div>
          <div className="text-xs text-muted-foreground">
            {inicial.activo ? `Aviso ${inicial.horaAviso}, de nuevo ${inicial.horaLimite}` : "Pausado"} · {inicial.historial.length} de los
            últimos 30 días
          </div>
        </button>
        <Button size="sm" variant="ghost" onClick={() => guardar({ activo: !d.activo })}>
          {inicial.activo ? "Pausar" : "Activar"}
        </Button>
      </div>
      {abierto && (
        <>
          <CamposSuplemento d={d} set={setD} />
          <div className="flex gap-2">
            <Button className="flex-1" onClick={() => guardar()}>
              Guardar
            </Button>
            <BotonIcono
              etiqueta={`Eliminar ${inicial.nombre}`}
              onClick={() => onBorrar().catch((e) => toast.error((e as Error).message))}
            />
          </div>
        </>
      )}
    </li>
  );
}

function NuevoSuplemento({ onGuardar }: { onGuardar: (s: DatosSuplemento) => Promise<void> }) {
  const vacio: DatosSuplemento = { nombre: "", dosis: "", horaAviso: "09:00", horaLimite: "10:00", activo: true };
  const [d, setD] = useState<DatosSuplemento | null>(null);
  if (!d)
    return (
      <Button variant="secondary" onClick={() => setD(vacio)}>
        <Plus /> Agregar otro
      </Button>
    );
  return (
    <div className="grid gap-2 rounded-xl border border-border p-3">
      <CamposSuplemento d={d} set={setD} />
      <div className="flex gap-2">
        <Button
          className="flex-1"
          onClick={async () => {
            try {
              await onGuardar(d);
              toast.success("Agregado");
              setD(null);
            } catch (e) {
              toast.error((e as Error).message);
            }
          }}
        >
          Agregar
        </Button>
        <Button variant="ghost" onClick={() => setD(null)}>
          Cancelar
        </Button>
      </div>
    </div>
  );
}
