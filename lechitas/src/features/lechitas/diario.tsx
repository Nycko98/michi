"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import { Lightbulb, Pencil, Plus, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import { lechitasRepo as repo } from "@/application/use-lechitas";
import { SesionExpirada } from "@/infrastructure/http-lechitas";
import { ETIQUETAS_DIARIO, sumarDias, type EntradaDiario } from "@/domain/toma";

type Borrador = Omit<EntradaDiario, "id" | "registradoPor"> & { id?: string };

const textoEtiqueta = (id: string) => ETIQUETAS_DIARIO.find((e) => e.id === id)?.texto ?? id;

function fechaLarga(dia: string, hoy: string) {
  if (dia === hoy) return "Hoy";
  if (dia === sumarDias(hoy, -1)) return "Ayer";
  const [y, m, d] = dia.split("-").map(Number);
  const s = new Date(Date.UTC(y, m - 1, d)).toLocaleDateString("es-CL", {
    weekday: "long",
    day: "numeric",
    month: "long",
    timeZone: "UTC",
  });
  return s.charAt(0).toUpperCase() + s.slice(1);
}

/** Diario: lo que pasó un día (un llanto, una noche difícil…) y lo que funcionó, para volver a mirarlo. */
export function Diario({
  bebeId,
  nombreBebe,
  hoy,
  horaActual,
  nombres,
  onExpirada,
}: {
  bebeId: string;
  nombreBebe: string;
  hoy: string;
  horaActual: string;
  nombres: Map<string, string>;
  onExpirada: () => void;
}) {
  const [entradas, setEntradas] = useState<EntradaDiario[] | null>(null);
  const [filtro, setFiltro] = useState<string | null>(null);
  const [editando, setEditando] = useState<Borrador | null>(null);

  const cargar = useCallback(
    () =>
      repo
        .diario(bebeId)
        .then(setEntradas)
        .catch((e) => (e instanceof SesionExpirada ? onExpirada() : toast.error((e as Error).message))),
    [bebeId, onExpirada],
  );

  useEffect(() => {
    cargar();
    const id = setInterval(cargar, 30_000);
    return () => clearInterval(id);
  }, [cargar]);

  const usadas = useMemo(() => {
    const s = new Set((entradas ?? []).flatMap((e) => e.etiquetas));
    return ETIQUETAS_DIARIO.filter((e) => s.has(e.id));
  }, [entradas]);

  const porDia = useMemo(() => {
    const m = new Map<string, EntradaDiario[]>();
    for (const e of entradas ?? []) {
      if (filtro && !e.etiquetas.includes(filtro)) continue;
      m.set(e.fecha, [...(m.get(e.fecha) ?? []), e]);
    }
    return [...m.entries()];
  }, [entradas, filtro]);

  if (!entradas) return <p className="py-8 text-center text-muted-foreground">Cargando…</p>;

  const nueva = () => setEditando({ fecha: hoy, hora: horaActual, etiquetas: [], quePaso: "", queFunciono: "" });

  return (
    <div className="grid gap-4">
      <section className="grid gap-3 rounded-[28px] bg-muted p-4">
        <p className="text-[15px]">
          Anota lo que pasó con {nombreBebe} y, sobre todo, <b>lo que funcionó</b>. Así la próxima vez lo tienen a mano.
        </p>
        <Button size="lg" onClick={nueva}>
          <Plus /> Nueva entrada
        </Button>
      </section>

      {usadas.length > 0 && (
        <div className="flex flex-wrap gap-1.5" role="radiogroup" aria-label="Filtrar por tema">
          {[{ id: null, texto: "Todas" } as { id: string | null; texto: string }, ...usadas].map((e) => (
            <button
              key={e.id ?? "todas"}
              role="radio"
              aria-checked={filtro === e.id}
              onClick={() => setFiltro(e.id)}
              className={cn(
                "h-9 cursor-pointer rounded-full border px-3.5 text-sm font-extrabold",
                filtro === e.id ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
              )}
            >
              {e.texto}
            </button>
          ))}
        </div>
      )}

      {porDia.length === 0 && (
        <p className="py-6 text-center text-muted-foreground">
          {filtro ? "No hay entradas con ese tema." : "Todavía no hay nada en el diario."}
        </p>
      )}

      {porDia.map(([dia, lista]) => (
        <section key={dia} className="grid gap-2">
          <h2 className="text-lg font-black">{fechaLarga(dia, hoy)}</h2>
          {lista.map((e) => (
            <article key={e.id} className="grid gap-2 rounded-2xl bg-card p-4 ring-1 ring-border">
              <div className="flex flex-wrap items-center gap-1.5">
                {e.hora && <span className="mr-1 font-black tabular-nums">{e.hora}</span>}
                {e.etiquetas.map((t) => (
                  <span key={t} className="rounded-full bg-primary/10 px-2.5 py-0.5 text-xs font-extrabold text-primary">
                    {textoEtiqueta(t)}
                  </span>
                ))}
                <button
                  onClick={() => setEditando({ ...e })}
                  aria-label="Editar entrada"
                  className="ml-auto grid size-9 cursor-pointer place-items-center rounded-full text-muted-foreground hover:bg-muted"
                >
                  <Pencil className="size-4" />
                </button>
              </div>
              <p className="text-[15px] whitespace-pre-line">{e.quePaso}</p>
              {e.queFunciono && (
                <div className="flex gap-2 rounded-xl bg-ok/15 p-3 text-[15px]">
                  <Lightbulb className="mt-0.5 size-4 shrink-0 text-ok" aria-hidden />
                  <p className="whitespace-pre-line">
                    <b>Funcionó:</b> {e.queFunciono}
                  </p>
                </div>
              )}
              {e.registradoPor && nombres.get(e.registradoPor) && (
                <p className="text-xs text-muted-foreground">Anotó {nombres.get(e.registradoPor)}</p>
              )}
            </article>
          ))}
        </section>
      ))}

      <Dialog open={!!editando} onOpenChange={(o) => !o && setEditando(null)}>
        <DialogContent className="max-h-[90dvh] overflow-y-auto">
          {editando && (
            <Formulario
              key={editando.id ?? "nueva"}
              inicial={editando}
              hoy={hoy}
              onCerrar={() => setEditando(null)}
              onGuardar={async (b) => {
                await repo.guardarDiario(bebeId, b);
                await cargar();
              }}
              onBorrar={async (id) => {
                await repo.borrarDiario(bebeId, id);
                await cargar();
              }}
            />
          )}
        </DialogContent>
      </Dialog>
    </div>
  );
}

function Formulario({
  inicial,
  hoy,
  onCerrar,
  onGuardar,
  onBorrar,
}: {
  inicial: Borrador;
  hoy: string;
  onCerrar: () => void;
  onGuardar: (b: Borrador) => Promise<void>;
  onBorrar: (id: string) => Promise<void>;
}) {
  const [b, setB] = useState(inicial);
  const [guardando, setGuardando] = useState(false);
  const set = (c: Partial<Borrador>) => setB((x) => ({ ...x, ...c }));
  const alternar = (id: string) =>
    set({ etiquetas: b.etiquetas.includes(id) ? b.etiquetas.filter((x) => x !== id) : [...b.etiquetas, id] });

  const guardar = async () => {
    if (!b.quePaso.trim()) return toast.error("Cuenta qué pasó.");
    if (b.fecha > hoy) return toast.error("La fecha no puede ser futura.");
    setGuardando(true);
    try {
      await onGuardar({ ...b, hora: b.hora || null });
      toast.success(inicial.id ? "Entrada actualizada" : "Guardado en el diario");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setGuardando(false);
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar entrada" : "Nueva entrada"}</DialogTitle>
        <DialogDescription>Qué pasó y qué ayudó. Lo ven los dos.</DialogDescription>
      </DialogHeader>
      <div className="grid grid-cols-2 gap-3">
        <div className="grid gap-1.5">
          <Label htmlFor="d-fecha">Día</Label>
          <Input id="d-fecha" type="date" value={b.fecha} max={hoy} onChange={(e) => set({ fecha: e.target.value })} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="d-hora">Hora (opcional)</Label>
          <Input id="d-hora" type="time" value={b.hora ?? ""} onChange={(e) => set({ hora: e.target.value || null })} />
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label>Tema</Label>
        <div className="flex flex-wrap gap-1.5">
          {ETIQUETAS_DIARIO.map((t) => (
            <button
              key={t.id}
              type="button"
              aria-pressed={b.etiquetas.includes(t.id)}
              onClick={() => alternar(t.id)}
              className={cn(
                "h-9 cursor-pointer rounded-full border px-3 text-sm font-extrabold",
                b.etiquetas.includes(t.id) ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
              )}
            >
              {t.texto}
            </button>
          ))}
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="d-paso">¿Qué pasó?</Label>
        <textarea
          id="d-paso"
          rows={3}
          maxLength={1500}
          value={b.quePaso}
          onChange={(e) => set({ quePaso: e.target.value })}
          placeholder="Tuvo un llanto que no paraba por unos 40 min…"
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="d-func">¿Qué funcionó? (opcional)</Label>
        <textarea
          id="d-func"
          rows={3}
          maxLength={1500}
          value={b.queFunciono}
          onChange={(e) => set({ queFunciono: e.target.value })}
          placeholder="Se durmió una siesta y después tomó lechita"
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <Button size="lg" onClick={guardar} disabled={guardando}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => {
            try {
              await onBorrar(inicial.id!);
              toast.success("Entrada eliminada");
              onCerrar();
            } catch (e) {
              toast.error((e as Error).message);
            }
          }}
        >
          <Trash2 /> Eliminar
        </Button>
      )}
    </>
  );
}
