"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import { ChevronLeft, ChevronRight, Settings } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { useLechitas, useSesion, lechitasRepo } from "@/application/use-lechitas";
import type { Cuidador } from "@/application/ports";
import { diaDe, etiquetaCorta, etiquetaLarga, horaCorta, horaDe, instanteDe, sumarDias, totalMl, type Toma } from "@/domain/toma";
import { Anillo } from "./anillo";
import { Teclado } from "./teclado";
import { ListaTomas } from "./lista-tomas";
import { BarrasDias } from "./barras-dias";
import { Reportes } from "./reportes";
import { EditarToma } from "./editar-toma";
import { Ajustes } from "./ajustes";
import { Login } from "./login";

export function LechitasApp() {
  const { session, estado, enviarLink, salir } = useSesion();
  if (estado === "cargando") return <Centro>Cargando…</Centro>;
  if (estado === "fuera" || !session) return <Login onEnviar={enviarLink} />;
  return <Registro userId={session.user.id} email={session.user.email ?? ""} onSalir={salir} />;
}

function Centro({ children }: { children: React.ReactNode }) {
  return <main className="grid min-h-dvh place-items-center p-6 text-center text-muted-foreground">{children}</main>;
}

function useAhora() {
  const [ahora, setAhora] = useState(() => new Date());
  useEffect(() => {
    const id = setInterval(() => setAhora(new Date()), 30_000);
    return () => clearInterval(id);
  }, []);
  return ahora;
}

function Registro({ userId, email, onSalir }: { userId: string; email: string; onSalir: () => void }) {
  const l = useLechitas(userId);
  const ahora = useAhora();
  const tz = l.bebe?.zonaHoraria ?? "America/Santiago";
  const hoy = diaDe(ahora, tz);
  const [sel, setSel] = useState<string | null>(null);
  const dia = sel ?? hoy;
  const esHoy = dia === hoy;
  const [horaManual, setHoraManual] = useState<string | null>(null);
  const hora = horaManual ?? (esHoy ? horaDe(ahora, tz) : "");
  const [ocupado, setOcupado] = useState(false);
  const [editando, setEditando] = useState<Toma | null>(null);
  const [ajustes, setAjustes] = useState(false);
  const [cuidadores, setCuidadores] = useState<Cuidador[]>([]);

  const cargarCuidadores = useCallback(() => {
    if (l.bebe)
      lechitasRepo
        .cuidadores(l.bebe.id)
        .then(setCuidadores)
        .catch(() => {});
  }, [l.bebe]);
  useEffect(cargarCuidadores, [cargarCuidadores]);

  const nombres = useMemo(() => {
    const m = new Map<string, string>();
    if (cuidadores.length > 1) for (const c of cuidadores) if (c.nombre) m.set(c.userId, c.nombre);
    return m;
  }, [cuidadores]);
  const miNombre = cuidadores.find((c) => c.userId === userId)?.nombre ?? "";

  const irA = (d: string | null) => {
    setSel(d === hoy ? null : d);
    setHoraManual(null);
  };

  if (l.error && !l.bebes) return <Centro>No se pudo cargar: {l.error}</Centro>;
  if (!l.bebes) return <Centro>Cargando…</Centro>;
  if (!l.bebe)
    return (
      <Centro>
        <div className="grid gap-3">
          <p>
            Tu correo <b>{email}</b> no tiene acceso a ningún registro todavía. Pide que te inviten desde Ajustes.
          </p>
          <Button variant="outline" onClick={onSalir}>
            Cerrar sesión
          </Button>
        </div>
      </Centro>
    );

  const bebe = l.bebe;
  const tomasDia = l.porDia.get(dia) ?? [];
  const total = totalMl(tomasDia);
  const semana = Array.from({ length: 7 }, (_, i) => sumarDias(dia, i - 6));

  const anotar = async (ml: number, aprox: boolean) => {
    if (!hora) {
      toast.error("Indica la hora de la toma.");
      return false;
    }
    setOcupado(true);
    try {
      await l.anotar(instanteDe(dia, hora, tz), ml, aprox);
      setHoraManual(null);
      return true;
    } catch (e) {
      toast.error((e as Error).message);
      return false;
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async (t: Toma) => {
    try {
      await l.borrar(t);
      toast(`Borrada: ${horaCorta(horaDe(t.tomadaEn, tz))}, ${t.ml} ml`, {
        duration: 6000,
        action: { label: "Deshacer", onClick: () => l.restaurar(t).catch((e) => toast.error((e as Error).message)) },
      });
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <div className="mx-auto max-w-[980px] px-[max(4vw,14px)] pt-4 pb-12">
      <header className="mb-3.5 flex flex-wrap items-center gap-2">
        <h1 className="mr-auto text-2xl leading-none font-black md:text-3xl">Lechitas de {bebe.nombre}</h1>
        <div className="flex items-center gap-1.5">
          <Button
            variant="secondary"
            size="icon"
            className="rounded-full"
            aria-label="Día anterior"
            onClick={() => irA(sumarDias(dia, -1))}
          >
            <ChevronLeft />
          </Button>
          <div className="min-w-0 text-center font-extrabold capitalize md:min-w-40">
            {esHoy ? `Hoy, ${etiquetaCorta(dia)}` : etiquetaLarga(dia)}
          </div>
          <Button
            variant="secondary"
            size="icon"
            className="rounded-full"
            aria-label="Día siguiente"
            disabled={esHoy}
            onClick={() => irA(sumarDias(dia, 1))}
          >
            <ChevronRight />
          </Button>
          {!esHoy && (
            <Button variant="secondary" className="rounded-full" onClick={() => irA(null)}>
              Hoy
            </Button>
          )}
          <Button variant="ghost" size="icon" className="rounded-full" aria-label="Ajustes" onClick={() => setAjustes(true)}>
            <Settings />
          </Button>
        </div>
      </header>

      <section className="grid gap-5 rounded-[28px] bg-muted p-4 md:grid-cols-2 md:p-7">
        <Anillo total={total} meta={bebe.metaMl} />
        <Teclado hora={hora} onHora={setHoraManual} onAnotar={anotar} ocupado={ocupado} />
      </section>

      <div className="mt-5 grid gap-5 md:grid-cols-2">
        <section>
          <h2 className="mb-2 text-xl font-black">Tomas del día</h2>
          <ListaTomas tomas={tomasDia} tz={tz} nombres={nombres} onEditar={setEditando} onBorrar={borrar} />
        </section>
        <section>
          <h2 className="mb-2 text-xl font-black">Últimos 7 días</h2>
          <BarrasDias dias={semana} porDia={l.porDia} meta={bebe.metaMl} seleccionado={dia} onElegir={irA} />
        </section>
      </div>

      <Reportes hoy={hoy} porDia={l.porDia} meta={bebe.metaMl} nacimiento={bebe.nacimiento} nombre={bebe.nombre} />

      <p className="mt-4 text-sm text-muted-foreground">
        {l.error
          ? `Problema de conexión: ${l.error}`
          : l.sincronizado
            ? "Sincronizado en tiempo real con tu familia."
            : "Cargando registro…"}
      </p>

      <EditarToma toma={editando} tz={tz} onCerrar={() => setEditando(null)} onGuardar={l.editar} />
      <Ajustes
        abierto={ajustes}
        onCerrar={() => setAjustes(false)}
        bebe={bebe}
        miNombre={miNombre}
        email={email}
        onMeta={l.cambiarMeta}
        onNombreCambiado={cargarCuidadores}
        onSalir={onSalir}
      />
    </div>
  );
}
