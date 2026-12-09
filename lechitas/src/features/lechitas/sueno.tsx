"use client";

import { useEffect, useState } from "react";
import { Moon, Pencil, Plus, Sun, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils";
import {
  diaDe,
  duracion,
  esNoche,
  etiquetaSemana,
  horaCorta,
  horaDe,
  instanteDe,
  minutosDespierta,
  minutosSueno,
  sumarDias,
  suenosDelDia,
  type Sueno as TSueno,
} from "@/domain/toma";

type Acciones = {
  iniciar: (en: Date) => Promise<void>;
  terminar: (en: Date) => Promise<void>;
  guardar: (s: { id?: string; inicio: Date; fin: Date | null }) => Promise<void>;
  borrar: (id: string) => Promise<void>;
};

/** Reloj que avanza cada 30 s para el contador "durmiendo hace…". */
function useReloj() {
  const [ahora, setAhora] = useState(() => new Date());
  useEffect(() => {
    const id = setInterval(() => setAhora(new Date()), 30_000);
    return () => clearInterval(id);
  }, []);
  return ahora;
}

export function Sueno({
  hoy,
  tz,
  suenos,
  nombreBebe,
  nombres,
  acciones,
}: {
  hoy: string;
  tz: string;
  suenos: TSueno[];
  nombreBebe: string;
  nombres: Map<string, string>;
  acciones: Acciones;
}) {
  const ahora = useReloj();
  const enCurso = suenos.find((s) => !s.fin) ?? null;
  // Desde cuándo está despierta: el último "despertó" anotado.
  const desperto = enCurso
    ? null
    : suenos.reduce<Date | null>((max, s) => (s.fin && (!max || s.fin > max) ? s.fin : max), null);
  const [horaManual, setHoraManual] = useState<string | null>(null);
  const hora = horaManual ?? horaDe(ahora, tz);
  const [ocupado, setOcupado] = useState(false);
  const [editando, setEditando] = useState<{ id?: string; inicio: Date; fin: Date | null } | null>(null);

  const totHoy = minutosSueno(suenos, hoy, tz, ahora);
  const despiertaHoy = minutosDespierta(suenos, hoy, tz, ahora);
  const deHoy = suenosDelDia(suenos, hoy, tz, ahora);
  const dias = Array.from({ length: 7 }, (_, i) => sumarDias(hoy, -i));
  const maxDia = Math.max(60 * 14, ...dias.map((d) => minutosSueno(suenos, d, tz, ahora).total));

  const instante = () => {
    // Si la hora elegida es "más tarde" que ahora, se asume que fue ayer (p. ej. 23:50 anotado a las 00:10).
    const t = instanteDe(hoy, hora, tz);
    return t.getTime() > ahora.getTime() + 5 * 60_000 ? instanteDe(sumarDias(hoy, -1), hora, tz) : t;
  };

  const boton = async () => {
    setOcupado(true);
    try {
      if (enCurso) {
        await acciones.terminar(instante());
        toast.success(`${nombreBebe} despertó · durmió ${duracion((instante().getTime() - enCurso.inicio.getTime()) / 60_000)}`);
      } else {
        await acciones.iniciar(instante());
        toast.success(`${nombreBebe} se durmió a las ${horaCorta(hora)} 😴`);
      }
      setHoraManual(null);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  return (
    <div className="grid gap-5">
      <section
        className={cn(
          "grid gap-4 rounded-[28px] p-4 transition-colors md:p-7",
          enCurso ? "bg-[#2a2140] text-[#f3eefb] dark:bg-[#241a33]" : "bg-muted",
        )}
      >
        <div className="text-center">
          {enCurso ? (
            <>
              <Moon className="mx-auto mb-1 size-8" />
              <div className="text-lg font-extrabold">{nombreBebe} está durmiendo</div>
              <div className="text-5xl font-black tabular-nums">{duracion((ahora.getTime() - enCurso.inicio.getTime()) / 60_000)}</div>
              <div className="text-sm opacity-80">
                desde las {horaCorta(horaDe(enCurso.inicio, tz))}
                {diaDe(enCurso.inicio, tz) !== hoy && " de ayer"}
              </div>
            </>
          ) : (
            <>
              <Sun className="mx-auto mb-1 size-8 text-primary" />
              <div className="text-lg font-extrabold">{nombreBebe} está despierta</div>
              {desperto && (
                <>
                  <div className="text-5xl font-black tabular-nums">
                    {duracion(Math.max(0, (ahora.getTime() - desperto.getTime()) / 60_000))}
                  </div>
                  <div className="text-sm text-muted-foreground">
                    desde las {horaCorta(horaDe(desperto, tz))}
                    {diaDe(desperto, tz) !== hoy && " de ayer"}
                  </div>
                </>
              )}
              <div className={cn("text-sm text-muted-foreground", desperto && "mt-1")}>Hoy durmió {duracion(totHoy.total)} · despierta {duracion(despiertaHoy)}</div>
            </>
          )}
        </div>
        <Button
          size="lg"
          disabled={ocupado}
          onClick={boton}
          className={cn("h-16 rounded-2xl text-xl font-black", enCurso && "bg-[#f7c948] text-[#2a2140] hover:bg-[#f7c948]/90")}
        >
          {enCurso ? (
            <>
              <Sun className="size-6" /> Despertó
            </>
          ) : (
            <>
              <Moon className="size-6" /> Se durmió
            </>
          )}
        </Button>
        <div className="flex items-center gap-2">
          <Label htmlFor="hora-sueno" className={cn(enCurso && "text-[#f3eefb]/80")}>
            Hora
          </Label>
          <Input id="hora-sueno" type="time" value={hora} onChange={(e) => setHoraManual(e.target.value)} className="flex-1" />
        </div>
      </section>

      <div className="grid grid-cols-2 gap-2 text-center">
        {[
          ["Dormida hoy", totHoy.total],
          ["Despierta hoy", despiertaHoy],
          ["Siestas", totHoy.siesta],
          ["Noche", totHoy.noche],
        ].map(([t, m]) => (
          <div key={t} className="rounded-2xl bg-muted p-3">
            <b className="block text-xl leading-tight font-black">{duracion(m as number)}</b>
            <span className="text-xs font-bold text-muted-foreground">{t}</span>
          </div>
        ))}
      </div>

      <div className="grid gap-5 md:grid-cols-2">
        <section>
          <div className="mb-2 flex items-center">
            <h2 className="mr-auto text-xl font-black">Sueños de hoy</h2>
            <Button
              size="sm"
              variant="secondary"
              onClick={() => setEditando({ inicio: instanteDe(hoy, "13:00", tz), fin: instanteDe(hoy, "14:00", tz) })}
            >
              <Plus /> Agregar
            </Button>
          </div>
          {deHoy.length ? (
            <ul>
              {deHoy.map((s) => {
                const quien = s.registradoPor ? nombres.get(s.registradoPor) : undefined;
                return (
                  <li key={s.id}>
                    <button
                      onClick={() => setEditando(s)}
                      className="flex w-full cursor-pointer items-center gap-2.5 border-b border-border py-2 text-left hover:bg-muted/50"
                    >
                      {esNoche(s, tz) ? (
                        <Moon className="size-4 shrink-0 text-primary" />
                      ) : (
                        <Sun className="size-4 shrink-0 text-primary" />
                      )}
                      <span className="font-extrabold tabular-nums">
                        {horaCorta(horaDe(s.inicio, tz))} – {s.fin ? horaCorta(horaDe(s.fin, tz)) : "ahora"}
                      </span>
                      <span className="mr-auto text-sm text-muted-foreground">
                        {duracion(((s.fin ?? ahora).getTime() - s.inicio.getTime()) / 60_000)}
                      </span>
                      {quien && <span className="text-xs text-muted-foreground">{quien}</span>}
                      <Pencil className="size-4 shrink-0 text-muted-foreground" />
                    </button>
                  </li>
                );
              })}
            </ul>
          ) : (
            <p className="py-2 text-muted-foreground">Sin sueños anotados hoy.</p>
          )}
        </section>

        <section>
          <h2 className="mb-2 text-xl font-black">Últimos días</h2>
          <ul className="grid gap-0.5">
            {dias.map((d) => {
              const t = minutosSueno(suenos, d, tz, ahora);
              return (
                <li key={d} className="grid grid-cols-[4.5em_minmax(0,1fr)_5.5em] items-center gap-2 py-1.5 text-[15px]">
                  <span className={cn("font-extrabold capitalize", d === hoy && "text-primary")}>
                    {d === hoy ? "Hoy" : d === sumarDias(hoy, -1) ? "Ayer" : etiquetaSemana(d)}
                  </span>
                  <span
                    className="flex h-4 overflow-hidden rounded-full bg-muted"
                    title={`Siestas ${duracion(t.siesta)} · Noche ${duracion(t.noche)}`}
                  >
                    <span className="block h-full bg-[#2a2140] dark:bg-[#8f7cc9]" style={{ width: `${(t.noche / maxDia) * 100}%` }} />
                    <span className="block h-full bg-primary" style={{ width: `${(t.siesta / maxDia) * 100}%` }} />
                  </span>
                  <span className="text-right font-extrabold whitespace-nowrap tabular-nums">{t.total ? duracion(t.total) : "–"}</span>
                </li>
              );
            })}
          </ul>
          <p className="mt-1 flex gap-3 text-xs text-muted-foreground">
            <span className="flex items-center gap-1">
              <span className="size-2.5 rounded-full bg-[#2a2140] dark:bg-[#8f7cc9]" /> Noche (empieza 19:00–6:00)
            </span>
            <span className="flex items-center gap-1">
              <span className="size-2.5 rounded-full bg-primary" /> Siestas
            </span>
          </p>
        </section>
      </div>

      <EditorSueno sueno={editando} tz={tz} onCerrar={() => setEditando(null)} acciones={acciones} />
    </div>
  );
}

function EditorSueno({
  sueno,
  tz,
  onCerrar,
  acciones,
}: {
  sueno: { id?: string; inicio: Date; fin: Date | null } | null;
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  return (
    <Dialog open={!!sueno} onOpenChange={(o) => !o && onCerrar()}>
      <DialogContent>
        {sueno && <Form key={sueno.id ?? "nuevo"} inicial={sueno} tz={tz} onCerrar={onCerrar} acciones={acciones} />}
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
  inicial: { id?: string; inicio: Date; fin: Date | null };
  tz: string;
  onCerrar: () => void;
  acciones: Acciones;
}) {
  const [diaIni, setDiaIni] = useState(diaDe(inicial.inicio, tz));
  const [horaIni, setHoraIni] = useState(horaDe(inicial.inicio, tz));
  const [horaFin, setHoraFin] = useState(inicial.fin ? horaDe(inicial.fin, tz) : "");
  const [ocupado, setOcupado] = useState(false);

  const guardar = async () => {
    const inicio = instanteDe(diaIni, horaIni, tz);
    // Si la hora de despertar es "antes" que la de dormir, despertó al día siguiente.
    let fin: Date | null = null;
    if (horaFin) {
      fin = instanteDe(diaIni, horaFin, tz);
      if (fin <= inicio) fin = instanteDe(sumarDias(diaIni, 1), horaFin, tz);
    }
    setOcupado(true);
    try {
      await acciones.guardar({ id: inicial.id, inicio, fin });
      toast.success("Sueño guardado");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async () => {
    if (!inicial.id) return;
    try {
      await acciones.borrar(inicial.id);
      toast("Sueño eliminado");
      onCerrar();
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <>
      <DialogHeader>
        <DialogTitle>{inicial.id ? "Editar sueño" : "Agregar sueño"}</DialogTitle>
        <DialogDescription>Si despertó después de medianoche, pon la hora tal cual: se cuenta al día siguiente.</DialogDescription>
      </DialogHeader>
      <div className="grid gap-1.5">
        <Label htmlFor="s-dia">Día en que se durmió</Label>
        <Input id="s-dia" type="date" value={diaIni} onChange={(e) => setDiaIni(e.target.value)} />
      </div>
      <div className="grid grid-cols-2 gap-3">
        <div className="grid gap-1.5">
          <Label htmlFor="s-ini">Se durmió</Label>
          <Input id="s-ini" type="time" value={horaIni} onChange={(e) => setHoraIni(e.target.value)} />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="s-fin">Despertó</Label>
          <Input id="s-fin" type="time" value={horaFin} onChange={(e) => setHoraFin(e.target.value)} />
        </div>
      </div>
      {!horaFin && <p className="text-sm text-muted-foreground">Sin hora de despertar = sigue durmiendo.</p>}
      <Button size="lg" onClick={guardar} disabled={ocupado}>
        {ocupado ? "Guardando…" : "Guardar"}
      </Button>
      {inicial.id && (
        <Button variant="ghost" className="text-destructive" onClick={borrar}>
          <Trash2 /> Eliminar
        </Button>
      )}
    </>
  );
}
