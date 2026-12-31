"use client";

import { Cargando } from "./logo";

import { useEffect, useMemo, useState } from "react";
import {
  Backpack,
  Baby,
  BookHeart,
  ClipboardList,
  ChevronLeft,
  ChevronRight,
  HeartPulse,
  Milk,
  Moon,
  Puzzle,
  Settings,
  Star,
} from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { useLechitas, useSesion } from "@/application/use-lechitas";
import type { Yo } from "@/application/ports";
import {
  diaComoFecha,
  diaDe,
  etiquetaCorta,
  etiquetaLarga,
  horaCorta,
  horaDe,
  compararDia,
  instanteDe,
  sumarDias,
  totalMl,
  type Toma,
} from "@/domain/toma";
import { Anillo } from "./anillo";
import { Teclado } from "./teclado";
import { ListaTomas } from "./lista-tomas";
import { BarrasDias } from "./barras-dias";
import { Reportes } from "./reportes";
import { EditarToma } from "./editar-toma";
import { Ajustes } from "./ajustes";
import { Login } from "./login";
import { ActivarFaceId } from "./activar-face-id";
import { ActivarAvisos } from "./avisos";
import { SuplementosHoy } from "./suplementos-hoy";
import { Panales } from "./panales";
import { Hitos } from "./hitos";
import { Salud } from "./salud";
import { Sueno } from "./sueno";
import { Juegos } from "./juegos";
import { Bolso } from "./bolso";
import { Resumen } from "./resumen";
import { Diario } from "./diario";
import { ComparacionDia } from "./comparacion";

export function LechitasApp({ tabInicial }: { tabInicial?: Tab }) {
  const { yo, estado, refrescar, salir, expirada } = useSesion();
  if (estado === "cargando") return <Cargando />;
  if (estado === "fuera" || !yo) return <Login onEntrar={refrescar} />;
  return (
    <Registro
      yo={yo}
      onSalir={salir}
      onExpirada={expirada}
      onCambios={refrescar}
      tabInicial={tabInicial}
    />
  );
}

function Centro({ children }: { children: React.ReactNode }) {
  return (
    <main className="grid min-h-dvh place-items-center p-6 text-center text-muted-foreground">
      {children}
    </main>
  );
}

function useAhora() {
  const [ahora, setAhora] = useState(() => new Date());
  useEffect(() => {
    const id = setInterval(() => setAhora(new Date()), 30_000);
    return () => clearInterval(id);
  }, []);
  return ahora;
}

type RegistroProps = {
  yo: Yo;
  onSalir: () => void;
  onExpirada: () => void;
  onCambios: () => void;
  tabInicial?: Tab;
};

function Registro({
  yo,
  onSalir,
  onExpirada,
  onCambios,
  tabInicial,
}: RegistroProps) {
  const l = useLechitas(onExpirada);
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
  const [diasVisibles, setDiasVisibles] = useState(7);
  const [tab, setTab] = useState<Tab>(() => tabInicial ?? leerTab());
  const cambiarTab = (t: Tab) => {
    setTab(t);
    window.scrollTo({ top: 0 });
    try {
      if (t !== "bolso" && t !== "resumen" && t !== "diario")
        localStorage.setItem("michi-tab", t);
    } catch {}
  };
  const ultimaToma = l.tomas.reduce<Toma | undefined>(
    (a, t) => (!a || t.tomadaEn > a.tomadaEn ? t : a),
    undefined,
  );
  const miembros = l.bebe?.miembros;
  const nombres = useMemo(() => {
    const m = new Map<string, string>();
    if (miembros && miembros.length > 1)
      for (const c of miembros) m.set(c.id, c.nombre);
    return m;
  }, [miembros]);

  const irA = (d: string | null) => {
    setSel(d === hoy ? null : d);
    setHoraManual(null);
  };

  if (l.error && l.bebe === undefined)
    return <Centro>No se pudo cargar: {l.error}</Centro>;
  if (l.bebe === undefined) return <Cargando />;
  if (!l.bebe)
    return (
      <Centro>
        <div className="grid gap-3">
          <p>
            Tu usuario <b>{yo.usuario}</b> no tiene acceso a ningún registro.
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
  // Hoy arriba y hacia atrás; "Ver más" suma una semana, hasta el primer día con registro.
  const primerDia = l.tomas.length
    ? diaDe(
        l.tomas.reduce((a, t) => (t.tomadaEn < a.tomadaEn ? t : a)).tomadaEn,
        tz,
      )
    : hoy;
  const totalDias = Math.max(
    1,
    Math.round(
      (diaComoFecha(hoy).getTime() - diaComoFecha(primerDia).getTime()) /
        86_400_000,
    ) + 1,
  );
  const recientes = Array.from(
    { length: Math.min(diasVisibles, totalDias) },
    (_, i) => sumarDias(hoy, -i),
  );

  const anotar = async (ml: number, aprox: boolean) => {
    if (!hora) {
      toast.error("Indica la hora de la toma.");
      return false;
    }
    setOcupado(true);
    try {
      await l.anotar(instanteDe(dia, hora, tz), ml, aprox, yo.id);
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
        action: {
          label: "Deshacer",
          onClick: () =>
            l.restaurar(t).catch((e) => toast.error((e as Error).message)),
        },
      });
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return (
    <div className="mx-auto max-w-[980px] px-[max(4vw,14px)] pt-4 pb-28">
      <header className="mb-3.5 flex flex-wrap items-center gap-2">
        <h1 className="mr-auto text-2xl leading-none font-black md:text-3xl">
          {TITULOS[tab](bebe.nombre)}
        </h1>
        {(tab === "tomas" || tab === "resumen") && (
          <div className="order-last flex w-full items-center justify-between gap-1.5 md:order-none md:w-auto md:justify-start">
            <Button
              variant="secondary"
              size="icon"
              className="rounded-full"
              aria-label="Día anterior"
              onClick={() => irA(sumarDias(dia, -1))}
            >
              <ChevronLeft />
            </Button>
            <div className="min-w-0 flex-1 text-center font-extrabold whitespace-nowrap capitalize md:min-w-40 md:flex-none">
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
              <Button
                variant="secondary"
                className="rounded-full"
                onClick={() => irA(null)}
              >
                Hoy
              </Button>
            )}
          </div>
        )}
        <div className="flex items-center gap-0.5 md:gap-1.5">
          <Button
            variant={tab === "diario" ? "default" : "ghost"}
            size="icon"
            className="rounded-full max-md:size-9"
            aria-label="Diario"
            onClick={() => cambiarTab(tab === "diario" ? leerTab() : "diario")}
          >
            <BookHeart />
          </Button>
          <Button
            variant={tab === "resumen" ? "default" : "ghost"}
            size="icon"
            className="rounded-full max-md:size-9"
            aria-label="Resumen del día"
            onClick={() =>
              cambiarTab(tab === "resumen" ? leerTab() : "resumen")
            }
          >
            <ClipboardList />
          </Button>
          <Button
            variant={tab === "bolso" ? "default" : "ghost"}
            size="icon"
            className="rounded-full max-md:size-9"
            aria-label="Bolso de Michi"
            onClick={() => cambiarTab(tab === "bolso" ? leerTab() : "bolso")}
          >
            <Backpack />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            className="rounded-full max-md:size-9"
            aria-label="Ajustes"
            onClick={() => setAjustes(true)}
          >
            <Settings />
          </Button>
        </div>
      </header>

      {l.bebes.length > 1 && (
        <div className="mb-3 flex gap-3 overflow-x-auto pb-1">
          {l.bebes.map((b) => {
            const activo = b.id === bebe.id;
            return (
              <button
                key={b.id}
                onClick={() => l.cambiarBebe(b)}
                className="flex shrink-0 cursor-pointer flex-col items-center gap-1"
                aria-label={`Cambiar a ${b.nombre}`}
                aria-current={activo ? "true" : undefined}
              >
                <span
                  className={`flex size-12 items-center justify-center rounded-full bg-secondary text-lg font-black text-primary ${activo ? "ring-2 ring-primary ring-offset-2 ring-offset-background" : ""}`}
                >
                  {b.nombre.trim().charAt(0).toUpperCase() || "\u00b7"}
                </span>
                <span className={`max-w-16 truncate text-xs ${activo ? "font-semibold" : "text-muted-foreground"}`}>
                  {b.nombre}
                </span>
              </button>
            );
          })}
        </div>
      )}

      {!yo.tienePasskey && <ActivarFaceId onListo={onCambios} />}
      <ActivarAvisos />
      {tab === "tomas" && esHoy && (
        <SuplementosHoy
          suplementos={l.suplementos}
          tz={tz}
          ahoraHHMM={horaDe(ahora, tz)}
          onDar={(id) => l.darDosis(id, yo.nombre)}
          onDeshacer={l.deshacerDosis}
        />
      )}

      {tab === "panales" && (
        <Panales
          hoy={hoy}
          ahoraHHMM={horaDe(ahora, tz)}
          tz={tz}
          porDia={l.panalesPorDia}
          nombres={nombres}
          onAnotar={(en, tipo, detalle) =>
            l.anotarPanal(en, tipo, detalle, yo.id)
          }
          onBorrar={l.borrarPanal}
          onRestaurar={l.restaurarPanal}
        />
      )}

      {tab === "sueno" && (
        <Sueno
          hoy={hoy}
          tz={tz}
          suenos={l.suenos}
          nombreBebe={bebe.nombre}
          nombres={nombres}
          acciones={l.sueno}
        />
      )}

      {tab === "diario" && (
        <Diario
          bebeId={bebe.id}
          nombreBebe={bebe.nombre}
          hoy={hoy}
          horaActual={horaDe(ahora, tz)}
          nombres={nombres}
          onExpirada={onExpirada}
        />
      )}

      {tab === "resumen" && (
        <Resumen
          bebeId={bebe.id}
          dia={dia}
          tz={tz}
          esHoy={esHoy}
          nombreBebe={bebe.nombre}
          yoId={yo.id}
          onExpirada={onExpirada}
        />
      )}

      {tab === "bolso" && (
        <Bolso
          bebeId={bebe.id}
          nombreBebe={bebe.nombre}
          onExpirada={onExpirada}
        />
      )}

      {tab === "juegos" && (
        <Juegos
          hoy={hoy}
          tz={tz}
          actividades={l.actividades}
          nombreBebe={bebe.nombre}
          nombres={nombres}
          acciones={l.juego}
          limitePantalla={bebe.limitePantalla}
          onLimitePantalla={l.cambiarLimitePantalla}
        />
      )}

      {tab === "salud" && (
        <Salud
          hoy={hoy}
          tz={tz}
          nacimiento={bebe.nacimiento}
          nombreBebe={bebe.nombre}
          mediciones={l.mediciones}
          vacunas={l.vacunas}
          vacunasExtra={l.vacunasExtra}
          examenes={l.examenes}
          nombres={nombres}
          citas={l.citas}
          acciones={l.salud}
        />
      )}

      {tab === "hitos" && (
        <Hitos
          hitos={l.hitos}
          hoy={hoy}
          nacimiento={bebe.nacimiento}
          nombreBebe={bebe.nombre}
          onGuardar={l.guardarHito}
          onBorrar={l.borrarHito}
        />
      )}

      {tab === "tomas" && (
        <>
          <section className="grid gap-5 rounded-[28px] bg-muted p-4 md:grid-cols-2 md:p-7">
            <Anillo total={total} meta={bebe.metaMl} />
            <Teclado
              hora={hora}
              onHora={setHoraManual}
              onAnotar={anotar}
              ocupado={ocupado}
              ultimaMl={ultimaToma?.ml}
            />
          </section>

          <div className="mt-5 grid gap-5 md:grid-cols-2">
            <section>
              <h2 className="mb-2 text-xl font-black">Tomas del día</h2>
              <ListaTomas
                tomas={tomasDia}
                tz={tz}
                nombres={nombres}
                onEditar={setEditando}
                onBorrar={borrar}
              />
              <ComparacionDia
                c={compararDia(
                  dia,
                  l.porDia,
                  tz,
                  esHoy ? minutoDelDia(horaDe(ahora, tz)) : 1440,
                )}
                esHoy={esHoy}
                meta={bebe.metaMl}
              />
            </section>
            <section>
              <h2 className="mb-2 text-xl font-black">Días</h2>
              <BarrasDias
                dias={recientes}
                porDia={l.porDia}
                meta={bebe.metaMl}
                seleccionado={dia}
                onElegir={irA}
                hoy={hoy}
              />
              {recientes.length < totalDias && (
                <Button
                  variant="secondary"
                  className="mt-2 w-full rounded-full"
                  onClick={() => setDiasVisibles((n) => n + 7)}
                >
                  Ver más
                </Button>
              )}
            </section>
          </div>

          <Reportes
            hoy={hoy}
            porDia={l.porDia}
            meta={bebe.metaMl}
            nacimiento={bebe.nacimiento}
            nombre={bebe.nombre}
          />
        </>
      )}

      <p className="mt-4 text-sm text-muted-foreground">
        {l.error
          ? `Problema de conexión: ${l.error}`
          : l.sincronizado
            ? "Se sincroniza solo con tu familia cada pocos segundos."
            : "Cargando registro…"}
      </p>

      <EditarToma
        toma={editando}
        tz={tz}
        onCerrar={() => setEditando(null)}
        onGuardar={l.editar}
      />
      <Ajustes
        abierto={ajustes}
        onCerrar={() => setAjustes(false)}
        bebe={bebe}
        bebes={l.bebes}
        onCambiarBebe={l.cambiarBebe}
        onCrearBebe={l.crearBebe}
        yo={yo}
        onMeta={l.cambiarMeta}
        onAvisoHoras={l.cambiarAvisoHoras}
        onAvisoTurno={l.cambiarAvisoTurno}
        onResumenHora={l.cambiarResumenHora}
        suplementos={l.suplementos}
        onGuardarSuplemento={l.guardarSuplemento}
        onBorrarSuplemento={l.borrarSuplemento}
        onCambios={() => {
          onCambios();
          l.recargarBebe();
        }}
        onSalir={onSalir}
      />

      <nav className="fixed inset-x-0 bottom-0 z-40 border-t border-border bg-background/95 pb-[env(safe-area-inset-bottom)] backdrop-blur">
        <div className="mx-auto grid max-w-xl grid-cols-6">
          {PESTANAS.map(({ id, texto, Icono }) => (
            <button
              key={id}
              onClick={() => cambiarTab(id)}
              aria-current={tab === id ? "page" : undefined}
              className={`grid cursor-pointer place-items-center gap-0.5 py-2 text-[11px] font-extrabold ${tab === id ? "text-primary" : "text-muted-foreground"}`}
            >
              <Icono className="size-6" />
              {texto}
            </button>
          ))}
        </div>
      </nav>
    </div>
  );
}

const minutoDelDia = (hhmm: string) => {
  const [h, m] = hhmm.split(":").map(Number);
  return h * 60 + m;
};

export type Tab =
  | "tomas"
  | "panales"
  | "sueno"
  | "juegos"
  | "salud"
  | "hitos"
  | "bolso"
  | "resumen"
  | "diario";
const PESTANAS: { id: Tab; texto: string; Icono: typeof Milk }[] = [
  { id: "tomas", texto: "Tomas", Icono: Milk },
  { id: "panales", texto: "Pañales", Icono: Baby },
  { id: "sueno", texto: "Sueño", Icono: Moon },
  { id: "juegos", texto: "Juegos", Icono: Puzzle },
  { id: "salud", texto: "Salud", Icono: HeartPulse },
  { id: "hitos", texto: "Hitos", Icono: Star },
];
const TITULOS: Record<Tab, (n: string) => string> = {
  tomas: (n) => `Tomas de ${n}`,
  panales: () => "Pañales",
  sueno: () => "Sueño",
  juegos: () => "Juegos",
  bolso: (n) => `Bolso de ${n}`,
  resumen: () => "Resumen del día",
  diario: (n) => `Diario de ${n}`,
  salud: (n) => `Salud de ${n}`,
  hitos: (n) => `Hitos de ${n}`,
};

function leerTab(): Tab {
  try {
    const t = localStorage.getItem("michi-tab");
    return t === "panales" ||
      t === "sueno" ||
      t === "juegos" ||
      t === "salud" ||
      t === "hitos"
      ? t
      : "tomas";
  } catch {
    return "tomas";
  }
}
