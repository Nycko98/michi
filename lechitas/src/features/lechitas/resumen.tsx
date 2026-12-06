"use client";

import { useCallback, useEffect, useState } from "react";
import { toast } from "sonner";
import { cn } from "@/lib/utils";
import { lechitasRepo as repo } from "@/application/use-lechitas";
import { SesionExpirada } from "@/infrastructure/http-lechitas";
import type { ResumenDia } from "@/application/ports";
import { ACTIVIDADES, duracion, horaDe, type TipoActividad } from "@/domain/toma";

/** Recuento del día: todo lo que se anotó y quién lo anotó. */
export function Resumen({
  bebeId,
  dia,
  tz,
  esHoy,
  nombreBebe,
  yoId,
  onExpirada,
}: {
  bebeId: string;
  dia: string;
  tz: string;
  esHoy: boolean;
  nombreBebe: string;
  yoId: string;
  onExpirada: () => void;
}) {
  const [r, setR] = useState<ResumenDia | null>(null);

  const cargar = useCallback(
    () =>
      repo
        .resumen(bebeId, dia)
        .then(setR)
        .catch((e) => (e instanceof SesionExpirada ? onExpirada() : toast.error((e as Error).message))),
    [bebeId, dia, onExpirada],
  );

  useEffect(() => {
    cargar();
    if (!esHoy) return;
    const id = setInterval(cargar, 30_000);
    return () => clearInterval(id);
  }, [cargar, esHoy]);

  if (!r || r.dia !== dia) return <p className="py-8 text-center text-muted-foreground">Cargando…</p>;

  const juegos = r.juegos.filter((j) => j.tipo !== "pantalla");
  const pantalla = r.juegos.find((j) => j.tipo === "pantalla");
  const minJuegos = juegos.reduce((a, j) => a + j.min, 0);
  const info = (t: string) => ACTIVIDADES.find((a) => a.id === (t as TipoActividad));
  const nombre = (id: string | null) => r.miembros.find((m) => m.id === id)?.nombre;
  const cumplida = r.tomas.ml >= r.metaMl;

  const tarjetas: { emoji: string; valor: string; texto: string; ok?: boolean }[] = [
    { emoji: "🍼", valor: `${r.tomas.ml} ml`, texto: `${r.tomas.n} tomas · meta ${r.metaMl}`, ok: cumplida },
    { emoji: "🧷", valor: `${r.panales.n}`, texto: `pañales · ${r.panales.caca} con caca` },
    { emoji: "😴", valor: r.sueno.min ? duracion(r.sueno.min) : "–", texto: `de sueño · ${r.sueno.n} ${r.sueno.n === 1 ? "vez" : "veces"}` },
    { emoji: "🧸", valor: minJuegos ? duracion(minJuegos) : "–", texto: "de juegos" },
  ];

  const yo = r.miembros.find((m) => m.id === yoId);
  const otros = r.miembros.filter((m) => m.id !== yoId);

  return (
    <div className="grid gap-5">
      {yo && <MiDia m={yo} nombreBebe={nombreBebe} esHoy={esHoy} info={info} />}

      <h2 className="-mb-2 text-xl font-black">{esHoy ? `Lo que va del día de ${nombreBebe}` : `El día de ${nombreBebe}`}</h2>

      <div className="grid grid-cols-2 gap-2">
        {tarjetas.map((t) => (
          <div key={t.emoji} className={cn("rounded-2xl p-3", t.ok ? "bg-ok/15" : "bg-muted")}>
            <div className="text-2xl font-black tabular-nums">
              <span aria-hidden className="mr-1.5">
                {t.emoji}
              </span>
              {t.valor}
            </div>
            <div className="text-sm font-bold text-muted-foreground">{t.texto}</div>
          </div>
        ))}
      </div>

      {(juegos.length > 0 || pantalla) && (
        <section>
          <h2 className="mb-2 text-xl font-black">Juegos</h2>
          <ul className="flex flex-wrap gap-1.5">
            {[...juegos, ...(pantalla ? [pantalla] : [])].map((j) => (
              <li key={j.tipo} className="rounded-full bg-muted px-3 py-1.5 text-sm font-bold">
                {info(j.tipo)?.emoji} {info(j.tipo)?.texto ?? j.tipo} · {duracion(j.min)}
              </li>
            ))}
          </ul>
        </section>
      )}

      {r.suplementos.length > 0 && (
        <section>
          <h2 className="mb-2 text-xl font-black">Suplementos</h2>
          <ul className="grid gap-1">
            {r.suplementos.map((s) => (
              <li key={s.nombre} className="flex items-center gap-2 text-[15px]">
                <span className={cn("font-extrabold", s.dado ? "text-ok" : "text-destructive")}>{s.dado ? "✓" : "✗"}</span>
                <span className="font-bold">{s.nombre}</span>
                <span className="text-muted-foreground">
                  {s.dado
                    ? `${s.en ? `a las ${horaDe(new Date(s.en), tz)}` : ""}${nombre(s.por) ? ` · ${nombre(s.por)}` : ""}`
                    : "no se marcó"}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}

      {r.hitos.length > 0 && (
        <section>
          <h2 className="mb-2 text-xl font-black">⭐ Hitos</h2>
          <ul className="grid gap-1">
            {r.hitos.map((h) => (
              <li key={h} className="font-bold">
                {h}
              </li>
            ))}
          </ul>
        </section>
      )}

      <section>
        <h2 className="mb-2 text-xl font-black">{otros.length === 1 ? `Lo que hizo ${otros[0].nombre}` : "Lo que hizo cada uno"}</h2>
        <div className="grid gap-2">
          {otros.map((m) => (
            <div key={m.id} className="rounded-2xl border bg-card p-3">
              <div className="mb-1.5 font-black">{m.nombre}</div>
              <div className="grid grid-cols-2 gap-x-3 gap-y-1 text-sm">
                <Dato n={m.tomas} texto={`tomas${m.ml ? ` · ${m.ml} ml` : ""}`} />
                <Dato n={m.panales} texto="pañales" />
                <Dato n={m.suenos} texto="sueños" />
                <Dato n={m.juegos} texto="juegos" />
                <Dato n={m.dosis} texto="dosis" />
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}

function Dato({ n, texto }: { n: number; texto: string }) {
  return (
    <span className={cn(n === 0 && "text-muted-foreground")}>
      <b className="text-base font-black tabular-nums">{n}</b> {texto}
    </span>
  );
}

/** Lo que hizo quien está mirando, en frases. */
function MiDia({
  m,
  nombreBebe,
  esHoy,
  info,
}: {
  m: ResumenDia["miembros"][number];
  nombreBebe: string;
  esHoy: boolean;
  info: (t: string) => { emoji: string; texto: string } | undefined;
}) {
  const plural = (n: number, uno: string, varios: string) => `${n} ${n === 1 ? uno : varios}`;
  const lineas: { emoji: string; texto: string }[] = [];
  if (m.tomas) lineas.push({ emoji: "🍼", texto: `Le diste ${plural(m.tomas, "toma", "tomas")} · ${m.ml} ml` });
  if (m.panales)
    lineas.push({ emoji: "🧷", texto: `Cambiaste ${plural(m.panales, "pañal", "pañales")}${m.cacas ? ` · ${m.cacas} con caca` : ""}` });
  if (m.suenos)
    lineas.push({ emoji: "😴", texto: `La hiciste dormir ${plural(m.suenos, "vez", "veces")}${m.suenoMin ? ` · ${duracion(m.suenoMin)}` : ""}` });
  for (const a of m.actividades)
    lineas.push({ emoji: info(a.tipo)?.emoji ?? "🧸", texto: `${info(a.tipo)?.texto ?? a.tipo} · ${duracion(a.min)}` });
  if (m.suplementos.length) lineas.push({ emoji: "💧", texto: `Le diste ${m.suplementos.join(", ")}` });
  for (const h of m.hitos) lineas.push({ emoji: "⭐", texto: h });

  return (
    <section className="rounded-[28px] bg-primary/10 p-4">
      <h2 className="mb-2 text-xl font-black">
        {esHoy ? "Tu día" : "Lo que hiciste"} con {nombreBebe}, {m.nombre}
      </h2>
      {lineas.length ? (
        <ul className="grid gap-1.5">
          {lineas.map((l) => (
            <li key={l.texto} className="flex gap-2 text-[15px] font-bold">
              <span aria-hidden>{l.emoji}</span>
              {l.texto}
            </li>
          ))}
        </ul>
      ) : (
        <p className="text-muted-foreground">{esHoy ? "Todavía no anotas nada hoy." : "Ese día no anotaste nada."}</p>
      )}
    </section>
  );
}
