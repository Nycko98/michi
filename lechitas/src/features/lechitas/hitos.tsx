"use client";

import { useState } from "react";
import { Pencil, Plus, Star, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { diaComoFecha, edadEn, HITOS_SUGERIDOS, mesesDeVida, type Hito } from "@/domain/toma";

type Borrador = { id?: string; fecha: string; titulo: string; nota: string };

export function Hitos({
  hitos,
  hoy,
  nacimiento,
  nombreBebe,
  onGuardar,
  onBorrar,
}: {
  hitos: Hito[];
  hoy: string;
  nacimiento: string | null;
  nombreBebe: string;
  onGuardar: (h: Borrador) => Promise<void>;
  onBorrar: (id: string) => Promise<void>;
}) {
  const [borrador, setBorrador] = useState<Borrador | null>(null);
  const meses = nacimiento ? mesesDeVida(nacimiento, hoy) : 0;
  const yaTiene = new Set(hitos.map((h) => h.titulo.toLowerCase()));
  const sugeridos = HITOS_SUGERIDOS.filter((s) => meses >= s.desde - 1 && meses <= s.hasta && !yaTiene.has(s.titulo.toLowerCase())).slice(
    0,
    6,
  );

  const fechaLarga = (f: string) =>
    diaComoFecha(f).toLocaleDateString("es-CL", { weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });

  return (
    <div className="grid gap-5">
      <section className="grid gap-3 rounded-[28px] bg-muted p-4 md:p-7">
        <Button size="lg" className="h-14 rounded-2xl text-lg font-black" onClick={() => setBorrador({ fecha: hoy, titulo: "", nota: "" })}>
          <Plus className="size-6" /> Nuevo hito
        </Button>
        {sugeridos.length > 0 && (
          <div className="grid gap-2">
            <span className="text-sm font-bold text-muted-foreground">Típicos para su edad · toca uno si ya pasó</span>
            <div className="flex flex-wrap gap-1.5">
              {sugeridos.map((s) => (
                <button
                  key={s.titulo}
                  onClick={() => setBorrador({ fecha: hoy, titulo: s.titulo, nota: "" })}
                  className="h-9 cursor-pointer rounded-full border border-border bg-card px-3 text-sm font-extrabold"
                >
                  {s.titulo}
                </button>
              ))}
            </div>
          </div>
        )}
      </section>

      <section>
        <h2 className="mb-3 text-xl font-black">Línea de tiempo</h2>
        {hitos.length ? (
          <ol className="relative grid gap-4 border-l-2 border-primary/30 pl-5">
            {hitos.map((h) => (
              <li key={h.id} className="relative">
                <span className="absolute top-1 -left-[31px] grid size-5 place-items-center rounded-full bg-primary text-primary-foreground">
                  <Star className="size-3 fill-current" />
                </span>
                <div className="rounded-2xl bg-card p-3 shadow-sm ring-1 ring-border">
                  <div className="flex items-start gap-2">
                    <div className="min-w-0 flex-1">
                      <div className="text-lg leading-tight font-black">{h.titulo}</div>
                      <div className="text-sm text-muted-foreground first-letter:uppercase">
                        {fechaLarga(h.fecha)}
                        {nacimiento && ` · tenía ${edadEn(nacimiento, h.fecha)}`}
                      </div>
                    </div>
                    <button
                      aria-label={`Editar ${h.titulo}`}
                      onClick={() => setBorrador({ id: h.id, fecha: h.fecha, titulo: h.titulo, nota: h.nota })}
                      className="grid size-9 cursor-pointer place-items-center rounded-full text-muted-foreground hover:bg-muted"
                    >
                      <Pencil className="size-4" />
                    </button>
                  </div>
                  {h.nota && <p className="mt-2 text-[15px] whitespace-pre-line">{h.nota}</p>}
                  {h.registradoPor && <p className="mt-1 text-xs text-muted-foreground">Anotado por {h.registradoPor}</p>}
                </div>
              </li>
            ))}
          </ol>
        ) : (
          <p className="text-muted-foreground">Todavía no hay hitos de {nombreBebe}.</p>
        )}
      </section>

      <EditorHito
        borrador={borrador}
        hoy={hoy}
        nacimiento={nacimiento}
        onCerrar={() => setBorrador(null)}
        onGuardar={onGuardar}
        onBorrar={onBorrar}
      />
    </div>
  );
}

function EditorHito({
  borrador,
  hoy,
  nacimiento,
  onCerrar,
  onGuardar,
  onBorrar,
}: {
  borrador: Borrador | null;
  hoy: string;
  nacimiento: string | null;
  onCerrar: () => void;
  onGuardar: (h: Borrador) => Promise<void>;
  onBorrar: (id: string) => Promise<void>;
}) {
  return (
    <Dialog open={!!borrador} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent>
        {borrador && (
          <Formulario
            key={borrador.id ?? "nuevo"}
            inicial={borrador}
            hoy={hoy}
            nacimiento={nacimiento}
            onCerrar={onCerrar}
            onGuardar={onGuardar}
            onBorrar={onBorrar}
          />
        )}
      </DialogContent>
    </Dialog>
  );
}

function Formulario({
  inicial,
  hoy,
  nacimiento,
  onCerrar,
  onGuardar,
  onBorrar,
}: {
  inicial: Borrador;
  hoy: string;
  nacimiento: string | null;
  onCerrar: () => void;
  onGuardar: (h: Borrador) => Promise<void>;
  onBorrar: (id: string) => Promise<void>;
}) {
  const [b, setB] = useState(inicial);
  const [ocupado, setOcupado] = useState(false);

  const guardar = async () => {
    if (!b.titulo.trim()) return toast.error("Escribe el hito.");
    setOcupado(true);
    try {
      await onGuardar(b);
      toast.success(b.id ? "Hito actualizado" : "Hito guardado ⭐");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async () => {
    if (!b.id || !confirmarBorrado()) return;
    try {
      await onBorrar(b.id);
      toast("Hito eliminado");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{b.id ? "Editar hito" : "Nuevo hito"}</DialogTitle>
        <DialogDescription>{nacimiento && b.fecha ? `Tenía ${edadEn(nacimiento, b.fecha)}.` : " "}</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="h-titulo">¿Qué pasó?</Label>
        <Input
          id="h-titulo"
          placeholder="Ej: Primera carcajada"
          maxLength={80}
          value={b.titulo}
          onChange={(e) => setB({ ...b, titulo: e.target.value })}
        />
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="h-fecha">Fecha</Label>
        <Input
          id="h-fecha"
          type="date"
          max={hoy}
          min={nacimiento ?? undefined}
          value={b.fecha}
          onChange={(e) => setB({ ...b, fecha: e.target.value })}
        />
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="h-nota">Nota (opcional)</Label>
        <textarea
          id="h-nota"
          rows={3}
          maxLength={1000}
          value={b.nota}
          onChange={(e) => setB({ ...b, nota: e.target.value })}
          placeholder="Cómo fue, dónde estaban, qué la hizo reír…"
          className="w-full rounded-xl border border-border bg-card px-3 py-2 text-base outline-none focus-visible:ring-[3px] focus-visible:ring-ring/60"
        />
      </div>
      <Button size="lg" onClick={guardar} disabled={ocupado}>
        {ocupado ? "Guardando…" : "Guardar"}
      </Button>
      {b.id && (
        <Button variant="ghost" className="text-destructive" onClick={borrar}>
          <Trash2 /> Eliminar hito
        </Button>
      )}
    </>
  );
}

// Confirmación simple sin diálogos del navegador: segundo toque dentro de 3 s.
let ultimoToque = 0;
function confirmarBorrado() {
  const ahora = Date.now();
  if (ahora - ultimoToque < 3000) return true;
  ultimoToque = ahora;
  toast("Toca de nuevo para eliminar el hito");
  return false;
}
