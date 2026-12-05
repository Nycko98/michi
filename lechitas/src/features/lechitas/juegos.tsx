"use client";

import { useEffect, useState } from "react";
import { Pencil, Play, Plus, Square, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import {
  ACTIVIDADES,
  actividadesDelDia,
  cronometro,
  diaDe,
  duracion,
  etiquetaSemana,
  horaCorta,
  horaDe,
  infoActividad,
  instanteDe,
  minutosActividades,
  sumarDias,
  type Actividad,
  type TipoActividad,
} from "@/domain/toma";

type Acciones = {
  iniciar: (tipo: TipoActividad, en: Date) => Promise<void>;
  terminar: (en: Date) => Promise<void>;
  guardar: (a: { id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string }) => Promise<void>;
  borrar: (id: string) => Promise<void>;
};

/** Reloj de 1 s mientras hay una actividad en curso (el tummy time se mide en minutos cortos). */
function useReloj(activo: boolean) {
  const [ahora, setAhora] = useState(() => new Date());
  useEffect(() => {
    const id = setInterval(() => setAhora(new Date()), activo ? 1000 : 30_000);
    return () => clearInterval(id);
  }, [activo]);
  return ahora;
}

export function Juegos({
  hoy,
  tz,
  actividades,
  nombreBebe,
  nombres,
  acciones,
}: {
  hoy: string;
  tz: string;
  actividades: Actividad[];
  nombreBebe: string;
  nombres: Map<string, string>;
  acciones: Acciones;
}) {
  const enCurso = actividades.find((a) => !a.fin) ?? null;
  const ahora = useReloj(!!enCurso);
  const [tipo, setTipo] = useState<TipoActividad>("tummy");
  const [ocupado, setOcupado] = useState(false);
  const [editando, setEditando] = useState<{ id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string } | null>(null);

  const totHoy = minutosActividades(actividades, hoy, tz, ahora);
  const deHoy = actividadesDelDia(actividades, hoy, tz, ahora);
  const dias = Array.from({ length: 7 }, (_, i) => sumarDias(hoy, -i));
  const tummyDia = (d: string) => Math.round(minutosActividades(actividades, d, tz, ahora).porTipo.get("tummy") ?? 0);
  const maxTummy = Math.max(30, ...dias.map(tummyDia));

  const boton = async () => {
    setOcupado(true);
    try {
      if (enCurso) {
        const fin = new Date();
        const ms = fin.getTime() - enCurso.inicio.getTime();
        await acciones.terminar(fin);
        toast.success(`${infoActividad(enCurso.tipo).texto}: ${duracion(ms / 60_000)} ${infoActividad(enCurso.tipo).emoji}`);
      } else {
        await acciones.iniciar(tipo, new Date());
      }
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  const info = enCurso ? infoActividad(enCurso.tipo) : infoActividad(tipo);

  return (
    <div className="grid gap-5">
      <section
        className={cn("grid gap-4 rounded-[28px] p-4 transition-colors md:p-7", enCurso ? "bg-primary/15 ring-2 ring-primary" : "bg-muted")}
      >
        {!enCurso && (
          <div className="grid grid-cols-4 gap-1.5">
            {ACTIVIDADES.map((a) => (
              <button
                key={a.id}
                onClick={() => setTipo(a.id)}
                className={cn(
                  "grid h-[4.5rem] cursor-pointer place-items-center rounded-2xl border px-1 text-center text-[11px] leading-tight font-extrabold",
                  tipo === a.id ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
                )}
              >
                <span className="text-2xl">{a.emoji}</span>
                {a.texto}
              </button>
            ))}
          </div>
        )}
        <div className="text-center">
          <div className="text-4xl">{info.emoji}</div>
          <div className="text-lg font-extrabold">{enCurso ? `${info.texto} en curso` : info.texto}</div>
          {enCurso ? (
            <>
              <div className="text-5xl font-black tabular-nums">{cronometro(ahora.getTime() - enCurso.inicio.getTime())}</div>
              <div className="text-sm text-muted-foreground">desde las {horaCorta(horaDe(enCurso.inicio, tz))}</div>
            </>
          ) : (
            <div className="text-sm text-muted-foreground">
              Hoy: {duracion(Math.round(totHoy.porTipo.get(tipo) ?? 0))} de {info.texto.toLowerCase()}
            </div>
          )}
        </div>
        <Button size="lg" disabled={ocupado} onClick={boton} className="h-16 rounded-2xl text-xl font-black">
          {enCurso ? (
            <>
              <Square className="size-5 fill-current" /> Terminar
            </>
          ) : (
            <>
              <Play className="size-5 fill-current" /> Empezar
            </>
          )}
        </Button>
        {enCurso && enCurso.tipo === "tummy" && (
          <p className="text-center text-xs text-muted-foreground">
            Siempre despierta y con un adulto mirando. Si se cansa o llora, se termina. 💗
          </p>
        )}
      </section>

      <section>
        <div className="mb-2 flex items-center">
          <h2 className="mr-auto text-xl font-black">Hoy · {duracion(totHoy.total)}</h2>
          <Button
            size="sm"
            variant="secondary"
            onClick={() => setEditando({ tipo: "tummy", inicio: new Date(Date.now() - 10 * 60_000), fin: new Date(), nota: "" })}
          >
            <Plus /> Agregar
          </Button>
        </div>
        {totHoy.total > 0 && (
          <div className="mb-2 flex flex-wrap gap-1.5">
            {ACTIVIDADES.filter((a) => (totHoy.porTipo.get(a.id) ?? 0) >= 1).map((a) => (
              <span key={a.id} className="rounded-full bg-muted px-3 py-1 text-sm font-extrabold">
                {a.emoji} {duracion(totHoy.porTipo.get(a.id)!)}
              </span>
            ))}
          </div>
        )}
        {deHoy.length ? (
          <ul>
            {deHoy.map((a) => {
              const quien = a.registradoPor ? nombres.get(a.registradoPor) : undefined;
              const i = infoActividad(a.tipo);
              return (
                <li key={a.id}>
                  <button
                    onClick={() => setEditando(a)}
                    className="flex w-full cursor-pointer items-center gap-2.5 border-b border-border py-2 text-left hover:bg-muted/50"
                  >
                    <span className="text-xl">{i.emoji}</span>
                    <span className="min-w-0 flex-1">
                      <span className="block font-extrabold">{i.texto}</span>
                      <span className="block text-sm text-muted-foreground tabular-nums">
                        {horaCorta(horaDe(a.inicio, tz))} – {a.fin ? horaCorta(horaDe(a.fin, tz)) : "ahora"} ·{" "}
                        {duracion(((a.fin ?? ahora).getTime() - a.inicio.getTime()) / 60_000)}
                        {a.nota && ` · ${a.nota}`}
                      </span>
                    </span>
                    {quien && <span className="text-xs text-muted-foreground">{quien}</span>}
                    <Pencil className="size-4 shrink-0 text-muted-foreground" />
                  </button>
                </li>
              );
            })}
          </ul>
        ) : (
          <p className="py-2 text-muted-foreground">Sin juegos anotados hoy. ¡A jugar con {nombreBebe}!</p>
        )}
      </section>

      <section>
        <h2 className="mb-2 text-xl font-black">🐢 Tummy time · últimos días</h2>
        <ul className="grid gap-0.5">
          {dias.map((d) => {
            const m = tummyDia(d);
            return (
              <li key={d} className="grid grid-cols-[4.5em_minmax(0,1fr)_4.5em] items-center gap-2 py-1.5 text-[15px]">
                <span className={cn("font-extrabold capitalize", d === hoy && "text-primary")}>
                  {d === hoy ? "Hoy" : d === sumarDias(hoy, -1) ? "Ayer" : etiquetaSemana(d)}
                </span>
                <span className="h-4 rounded-full bg-muted">
                  <span className="block h-full rounded-full bg-primary" style={{ width: `${(m / maxTummy) * 100}%` }} />
                </span>
                <span className="text-right font-extrabold whitespace-nowrap tabular-nums">{m ? duracion(m) : "–"}</span>
              </li>
            );
          })}
        </ul>
      </section>

      <EditorActividad actividad={editando} tz={tz} onCerrar={() => setEditando(null)} acciones={acciones} />
    </div>
  );
}

function EditorActividad({
  actividad,
  tz,
  onCerrar,
  acciones,
}: {
  actividad: { id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string } | null;
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  return (
    <Dialog open={!!actividad} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto">
        {actividad && <Form key={actividad.id ?? "nueva"} inicial={actividad} tz={tz} onCerrar={onCerrar} acciones={acciones} />}
      </DialogContent>
    </Dialog>
  );
}

function Form({
  inicial,
  tz,
  onCerrar,
  acciones,
}: {
  inicial: { id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string };
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [tipo, setTipo] = useState(inicial.tipo);
  const [dia, setDia] = useState(diaDe(inicial.inicio, tz));
  const [hIni, setHIni] = useState(horaDe(inicial.inicio, tz));
  const [hFin, setHFin] = useState(inicial.fin ? horaDe(inicial.fin, tz) : "");
  const [nota, setNota] = useState(inicial.nota);

  const guardar = async () => {
    const inicio = instanteDe(dia, hIni, tz);
    let fin: Date | null = null;
    if (hFin) {
      fin = instanteDe(dia, hFin, tz);
      if (fin <= inicio) fin = instanteDe(sumarDias(dia, 1), hFin, tz);
    }
    try {
      await acciones.guardar({ id: inicial.id, tipo, inicio, fin, nota });
      toast.success("Guardado");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar juego" : "Agregar juego"}</DialogTitle>
        <DialogDescription>Para anotar uno que se les pasó o corregir horas.</DialogDescription>
      </DialogHeader>
      <div className="grid grid-cols-4 gap-1.5">
        {ACTIVIDADES.map((a) => (
          <button
            key={a.id}
            onClick={() => setTipo(a.id)}
            className={cn(
              "grid h-16 cursor-pointer place-items-center rounded-xl border px-1 text-center text-[10px] leading-tight font-extrabold",
              tipo === a.id ? "border-primary bg-primary text-primary-foreground" : "border-border bg-card",
            )}
          >
            <span className="text-xl">{a.emoji}</span>
            {a.texto}
          </button>
        ))}
      </div>
      <div className="grid grid-cols-3 gap-2">
        <div className="grid gap-1.5">
          <Label htmlFor="a-dia">Día</Label>
          <Input id="a-dia" type="date" value={dia} onChange={(e) => setDia(e.target.value)} className="px-2 text-sm" />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="a-ini">Inicio</Label>
          <Input id="a-ini" type="time" value={hIni} onChange={(e) => setHIni(e.target.value)} className="px-2" />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="a-fin">Fin</Label>
          <Input id="a-fin" type="time" value={hFin} onChange={(e) => setHFin(e.target.value)} className="px-2" />
        </div>
      </div>
      <div className="grid gap-1.5">
        <Label htmlFor="a-nota">Nota (opcional)</Label>
        <Input
          id="a-nota"
          maxLength={300}
          value={nota}
          onChange={(e) => setNota(e.target.value)}
          placeholder="Levantó la cabeza, se rio…"
        />
      </div>
      <Button size="lg" onClick={guardar}>
        Guardar
      </Button>
      {inicial.id && (
        <Button
          variant="ghost"
          className="text-destructive"
          onClick={async () => {
            try {
              await acciones.borrar(inicial.id!);
              toast("Eliminado");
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
