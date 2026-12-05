"use client";

import { useCallback, useEffect, useState } from "react";
import { Check, Pencil, Plus, RotateCcw, Trash2, X } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils";
import { lechitasRepo as repo } from "@/application/use-lechitas";
import { SesionExpirada } from "@/infrastructure/http-lechitas";
import type { AccionBolso, ItemBolso } from "@/application/ports";

/** Lista del bolso: se marca al preparar la salida y se reinicia antes de la próxima. */
export function Bolso({ bebeId, nombreBebe, onExpirada }: { bebeId: string; nombreBebe: string; onExpirada: () => void }) {
  const [items, setItems] = useState<ItemBolso[] | null>(null);
  const [nuevo, setNuevo] = useState("");
  const [editando, setEditando] = useState(false);
  const [renombrar, setRenombrar] = useState<{ id: string; texto: string } | null>(null);

  const cargar = useCallback(
    () =>
      repo
        .bolso(bebeId)
        .then(setItems)
        .catch((e) => (e instanceof SesionExpirada ? onExpirada() : toast.error((e as Error).message))),
    [bebeId, onExpirada],
  );

  useEffect(() => {
    cargar();
    const id = setInterval(cargar, 10_000); // los dos pueden ir marcando a la vez
    return () => clearInterval(id);
  }, [cargar]);

  const accion = async (a: AccionBolso, id?: string, texto?: string) => {
    if (a === "marcar" || a === "desmarcar")
      setItems((xs) => xs?.map((x) => (x.id === id ? { ...x, marcado: a === "marcar" } : x)) ?? null);
    if (a === "reiniciar") setItems((xs) => xs?.map((x) => ({ ...x, marcado: false, marcadoPor: null })) ?? null);
    try {
      await repo.accionBolso(bebeId, a, id, texto);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      cargar();
    }
  };

  if (!items) return <p className="py-8 text-center text-muted-foreground">Cargando…</p>;
  const listos = items.filter((x) => x.marcado).length;
  const completo = items.length > 0 && listos === items.length;

  return (
    <div className="grid gap-4">
      <section className={cn("grid gap-3 rounded-[28px] p-4 md:p-6", completo ? "bg-ok/15" : "bg-muted")}>
        <div className="flex items-end justify-between">
          <div>
            <div className="text-4xl font-black tabular-nums">
              {listos}/{items.length}
            </div>
            <div className="text-sm font-bold text-muted-foreground">
              {completo ? `¡Todo listo para salir con ${nombreBebe}! 🎒` : "cosas en el bolso"}
            </div>
          </div>
          <Button
            variant="secondary"
            onClick={() => {
              accion("reiniciar");
              toast("Lista lista para la próxima salida");
            }}
          >
            <RotateCcw /> Empezar de nuevo
          </Button>
        </div>
        <div className="h-3 overflow-hidden rounded-full bg-card">
          <div
            className={cn("h-full rounded-full transition-[width]", completo ? "bg-ok" : "bg-primary")}
            style={{ width: `${items.length ? (listos / items.length) * 100 : 0}%` }}
          />
        </div>
      </section>

      <ul className="grid gap-1.5">
        {items.map((x) =>
          renombrar?.id === x.id ? (
            <li key={x.id} className="flex gap-2">
              <Input autoFocus value={renombrar.texto} maxLength={60} onChange={(e) => setRenombrar({ id: x.id, texto: e.target.value })} />
              <Button size="icon" aria-label="Guardar" onClick={() => (accion("renombrar", x.id, renombrar.texto), setRenombrar(null))}>
                <Check />
              </Button>
              <Button size="icon" variant="ghost" aria-label="Cancelar" onClick={() => setRenombrar(null)}>
                <X />
              </Button>
            </li>
          ) : (
            <li key={x.id} className="flex items-center gap-2">
              <button
                role="checkbox"
                aria-checked={x.marcado}
                onClick={() => accion(x.marcado ? "desmarcar" : "marcar", x.id)}
                className={cn(
                  "flex min-h-13 flex-1 cursor-pointer items-center gap-3 rounded-2xl border px-3 text-left",
                  x.marcado ? "border-ok/40 bg-ok/10" : "border-border bg-card",
                )}
              >
                <span
                  className={cn(
                    "grid size-7 shrink-0 place-items-center rounded-lg border-2",
                    x.marcado ? "border-ok bg-ok text-white" : "border-border",
                  )}
                >
                  {x.marcado && <Check className="size-4" />}
                </span>
                <span className={cn("flex-1 font-extrabold", x.marcado && "text-muted-foreground line-through")}>{x.texto}</span>
                {x.marcado && x.marcadoPor && <span className="text-xs text-muted-foreground">{x.marcadoPor}</span>}
              </button>
              {editando && (
                <>
                  <Button
                    size="icon"
                    variant="ghost"
                    aria-label={`Renombrar ${x.texto}`}
                    onClick={() => setRenombrar({ id: x.id, texto: x.texto })}
                  >
                    <Pencil />
                  </Button>
                  <Button
                    size="icon"
                    variant="ghost"
                    className="text-destructive"
                    aria-label={`Quitar ${x.texto}`}
                    onClick={() => accion("borrar", x.id)}
                  >
                    <Trash2 />
                  </Button>
                </>
              )}
            </li>
          ),
        )}
      </ul>

      <form
        className="flex gap-2"
        onSubmit={(e) => {
          e.preventDefault();
          if (!nuevo.trim()) return;
          accion("agregar", undefined, nuevo);
          setNuevo("");
        }}
      >
        <Input value={nuevo} maxLength={60} onChange={(e) => setNuevo(e.target.value)} placeholder="Agregar algo a la lista…" />
        <Button type="submit" size="icon" aria-label="Agregar">
          <Plus />
        </Button>
      </form>
      <Button variant="ghost" onClick={() => setEditando((v) => !v)}>
        {editando ? "Listo" : "Editar la lista"}
      </Button>
    </div>
  );
}
