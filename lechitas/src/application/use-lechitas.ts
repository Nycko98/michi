"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { httpAuth as auth, httpLechitas as repo, SesionExpirada } from "@/infrastructure/http-lechitas";
import {
  agruparPanales,
  agruparPorDia,
  validarMl,
  type CambiosToma,
  type Actividad,
  type TipoActividad,
  type Sueno,
  type Cita,
  type Medicion,
  type Vacuna,
  type VacunaExtra,
  type Examen,
  type DetalleCaca,
  type Hito,
  type Panal,
  type TipoPanal,
  type Toma,
} from "@/domain/toma";
import type { BebeFamilia, DatosSuplemento, Suplemento, Yo } from "./ports";

export type EstadoSesion = "cargando" | "fuera" | "dentro";

export function useSesion() {
  const [yo, setYo] = useState<Yo | null>(null);
  const [estado, setEstado] = useState<EstadoSesion>("cargando");

  const refrescar = useCallback(async () => {
    const y = await auth.yo().catch(() => null);
    setYo(y);
    setEstado(y ? "dentro" : "fuera");
    return y;
  }, []);

  useEffect(() => {
    let vivo = true;
    auth
      .yo()
      .catch(() => null)
      .then((y) => {
        if (!vivo) return;
        setYo(y);
        setEstado(y ? "dentro" : "fuera");
      });
    return () => {
      vivo = false;
    };
  }, []);

  const salir = useCallback(async () => {
    await auth.logout().catch(() => {});
    setYo(null);
    setEstado("fuera");
  }, []);

  const expirada = useCallback(() => {
    setYo(null);
    setEstado("fuera");
  }, []);

  return { yo, estado, refrescar, salir, expirada };
}

const CADA_MS = 15_000;

export function useLechitas(onExpirada: () => void) {
  const [bebe, setBebe] = useState<BebeFamilia | null | undefined>(undefined);
  const [bebes, setBebes] = useState<BebeFamilia[]>([]);
  const [tomas, setTomas] = useState<Toma[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [sincronizado, setSincronizado] = useState(false);
  const [suplementos, setSuplementos] = useState<Suplemento[]>([]);
  const [panales, setPanales] = useState<Panal[]>([]);
  const [hitos, setHitos] = useState<Hito[]>([]);
  const [mediciones, setMediciones] = useState<Medicion[]>([]);
  const [vacunas, setVacunas] = useState<Vacuna[]>([]);
  const [citas, setCitas] = useState<Cita[]>([]);
  const [vacunasExtra, setVacunasExtra] = useState<VacunaExtra[]>([]);
  const [examenes, setExamenes] = useState<Examen[]>([]);
  const [suenos, setSuenos] = useState<Sueno[]>([]);
  const [actividades, setActividades] = useState<Actividad[]>([]);
  const ocupado = useRef(0); // evita que el polling pise cambios en curso

  const fallo = useCallback(
    (e: unknown) => {
      if (e instanceof SesionExpirada) onExpirada();
      else setError((e as Error).message);
    },
    [onExpirada],
  );

  useEffect(() => {
    let vivo = true;
    repo
      .bebes()
      .then((bs) => {
        if (!vivo) return;
        setBebes(bs);
        const guardado = typeof localStorage !== "undefined" ? localStorage.getItem("bebePorDefecto") : null;
        setBebe(bs.find((b) => b.id === guardado) ?? bs[0] ?? null);
      })
      .catch((e) => vivo && fallo(e));
    return () => {
      vivo = false;
    };
  }, [fallo]);

  const bebeId = bebe?.id;

  useEffect(() => {
    if (!bebeId) return;
    let vivo = true;
    const cargar = () => {
      if (ocupado.current > 0 || document.visibilityState !== "visible") return;
      Promise.all([
        repo.tomas(bebeId),
        repo.suplementos(bebeId),
        repo.panales(bebeId),
        repo.hitos(bebeId),
        repo.mediciones(bebeId),
        repo.vacunas(bebeId),
        repo.citas(bebeId),
        repo.suenos(bebeId),
        repo.actividades(bebeId),
        repo.vacunasExtra(bebeId),
        repo.examenes(bebeId),
      ])
        .then(([ts, sups, pans, hs, meds, vacs, cits, sues, acts, vex, exs]) => {
          if (!vivo || ocupado.current > 0) return;
          setTomas(ts);
          setSuplementos(sups);
          setPanales(pans);
          setHitos(hs);
          setMediciones(meds);
          setVacunas(vacs);
          setCitas(cits);
          setSuenos(sues);
          setActividades(acts);
          setVacunasExtra(vex);
          setExamenes(exs);
          setSincronizado(true);
          setError(null);
        })
        .catch((e) => vivo && fallo(e));
    };
    cargar();
    const id = setInterval(cargar, CADA_MS);
    document.addEventListener("visibilitychange", cargar);
    return () => {
      vivo = false;
      clearInterval(id);
      document.removeEventListener("visibilitychange", cargar);
    };
  }, [bebeId, fallo]);

  const cambiarBebe = useCallback((b: BebeFamilia) => {
    setBebe(b);
    setTomas([]); setSuplementos([]); setPanales([]); setHitos([]); setMediciones([]);
    setVacunas([]); setCitas([]); setSuenos([]); setActividades([]); setVacunasExtra([]); setExamenes([]);
    setSincronizado(false);
    if (typeof localStorage !== "undefined") localStorage.setItem("bebePorDefecto", b.id);
  }, []);

  const crearBebe = useCallback(
    async (nombre: string, nacimiento: string | null) => {
      const zona = Intl.DateTimeFormat().resolvedOptions().timeZone || "America/Santiago";
      const b = await repo.crearBebe(nombre, nacimiento, zona);
      setBebes((xs) => [...xs, b]);
      cambiarBebe(b);
      return b;
    },
    [cambiarBebe],
  );

  const tz = bebe?.zonaHoraria ?? "America/Santiago";
  const porDia = useMemo(() => agruparPorDia(tomas, tz), [tomas, tz]);
  const panalesPorDia = useMemo(() => agruparPanales(panales, tz), [panales, tz]);

  const conCambio = useCallback(async <T>(fn: () => Promise<T>) => {
    ocupado.current++;
    try {
      return await fn();
    } finally {
      ocupado.current--;
    }
  }, []);

  const anotar = useCallback(
    async (tomadaEn: Date, ml: number, aprox: boolean, yoId: string) => {
      if (!bebeId) return;
      const invalido = validarMl(ml);
      if (invalido) throw new Error(invalido);
      const nueva: Toma = { id: crypto.randomUUID(), bebeId, tomadaEn, ml, aprox, registradoPor: yoId };
      setTomas((ts) => [...ts, nueva]);
      await conCambio(async () => {
        try {
          const real = await repo.guardar(bebeId, nueva, true);
          setTomas((ts) => ts.map((t) => (t.id === nueva.id ? real : t)));
        } catch (e) {
          setTomas((ts) => ts.filter((t) => t.id !== nueva.id));
          throw e;
        }
      });
    },
    [bebeId, conCambio],
  );

  const editar = useCallback(
    async (id: string, c: CambiosToma) => {
      if (!bebeId) return;
      const actual = tomas.find((t) => t.id === id);
      if (!actual) return;
      const ml = c.ml ?? actual.ml;
      const invalido = validarMl(ml);
      if (invalido) throw new Error(invalido);
      const real = await conCambio(() =>
        repo.guardar(bebeId, { id, ml, aprox: c.aprox ?? actual.aprox, tomadaEn: c.tomadaEn ?? actual.tomadaEn }),
      );
      setTomas((ts) => ts.map((t) => (t.id === id ? real : t)));
    },
    [bebeId, tomas, conCambio],
  );

  const borrar = useCallback(
    async (t: Toma) => {
      if (!bebeId) return;
      setTomas((ts) => ts.filter((x) => x.id !== t.id));
      await conCambio(async () => {
        try {
          await repo.borrar(bebeId, t.id);
        } catch (e) {
          setTomas((ts) => [...ts, t]);
          throw e;
        }
      });
    },
    [bebeId, conCambio],
  );

  const restaurar = useCallback(
    async (t: Toma) => {
      if (!bebeId) return;
      const real = await conCambio(() => repo.guardar(bebeId, t));
      setTomas((ts) => [...ts.filter((x) => x.id !== t.id), real]);
    },
    [bebeId, conCambio],
  );

  const cambiarMeta = useCallback(
    async (metaMl: number) => {
      if (!bebeId) return;
      await repo.cambiarMeta(bebeId, metaMl);
      setBebe((b) => (b ? { ...b, metaMl } : b));
    },
    [bebeId],
  );

  const cambiarAvisoHoras = useCallback(
    async (horas: number) => {
      if (!bebeId) return;
      await repo.cambiarAvisoHoras(bebeId, horas);
      setBebe((b) => (b ? { ...b, avisoTomasHoras: horas } : b));
    },
    [bebeId],
  );

  const cambiarAvisoTurno = useCallback(
    async (n: number) => {
      if (!bebeId) return;
      await repo.cambiarAvisoTurno(bebeId, n);
      setBebe((b) => (b ? { ...b, avisoTurno: n } : b));
    },
    [bebeId],
  );

  const cambiarLimitePantalla = useCallback(
    async (min: number) => {
      if (!bebeId) return;
      await repo.cambiarLimitePantalla(bebeId, min);
      setBebe((b) => (b ? { ...b, limitePantalla: min } : b));
    },
    [bebeId],
  );

  const cambiarResumenHora = useCallback(
    async (hora: number | null) => {
      if (!bebeId) return;
      await repo.cambiarResumenHora(bebeId, hora);
      setBebe((b) => (b ? { ...b, resumenHora: hora } : b));
    },
    [bebeId],
  );

  const recargarSuplementos = useCallback(async () => {
    if (bebeId) setSuplementos(await repo.suplementos(bebeId));
  }, [bebeId]);

  const darDosis = useCallback(
    async (id: string, nombreYo: string) => {
      if (!bebeId) return;
      setSuplementos((ss) => ss.map((s) => (s.id === id ? { ...s, dadoEn: new Date(), dadoPor: nombreYo } : s)));
      try {
        await conCambio(() => repo.darDosis(bebeId, id));
      } finally {
        await recargarSuplementos().catch(() => {});
      }
    },
    [bebeId, conCambio, recargarSuplementos],
  );

  const deshacerDosis = useCallback(
    async (id: string) => {
      if (!bebeId) return;
      setSuplementos((ss) => ss.map((s) => (s.id === id ? { ...s, dadoEn: null, dadoPor: null } : s)));
      try {
        await conCambio(() => repo.deshacerDosis(bebeId, id));
      } finally {
        await recargarSuplementos().catch(() => {});
      }
    },
    [bebeId, conCambio, recargarSuplementos],
  );

  const guardarSuplemento = useCallback(
    async (s: DatosSuplemento) => {
      if (!bebeId) return;
      await repo.guardarSuplemento(bebeId, s);
      await recargarSuplementos();
    },
    [bebeId, recargarSuplementos],
  );

  const borrarSuplemento = useCallback(
    async (id: string) => {
      if (!bebeId) return;
      await repo.borrarSuplemento(bebeId, id);
      await recargarSuplementos();
    },
    [bebeId, recargarSuplementos],
  );

  const anotarPanal = useCallback(
    async (cambiadoEn: Date, tipo: TipoPanal, detalle: DetalleCaca, yoId: string) => {
      if (!bebeId) return;
      const nuevo: Panal = { id: crypto.randomUUID(), bebeId, cambiadoEn, tipo, registradoPor: yoId, ...detalle };
      setPanales((ps) => [...ps, nuevo]);
      await conCambio(async () => {
        try {
          const real = await repo.guardarPanal(bebeId, nuevo, true);
          setPanales((ps) => ps.map((p) => (p.id === nuevo.id ? real : p)));
        } catch (e) {
          setPanales((ps) => ps.filter((p) => p.id !== nuevo.id));
          throw e;
        }
      });
    },
    [bebeId, conCambio],
  );

  const borrarPanal = useCallback(
    async (p: Panal) => {
      if (!bebeId) return;
      setPanales((ps) => ps.filter((x) => x.id !== p.id));
      await conCambio(async () => {
        try {
          await repo.borrarPanal(bebeId, p.id);
        } catch (e) {
          setPanales((ps) => [...ps, p]);
          throw e;
        }
      });
    },
    [bebeId, conCambio],
  );

  const restaurarPanal = useCallback(
    async (p: Panal) => {
      if (!bebeId) return;
      const real = await conCambio(() => repo.guardarPanal(bebeId, p));
      setPanales((ps) => [...ps.filter((x) => x.id !== p.id), real]);
    },
    [bebeId, conCambio],
  );

  const guardarHito = useCallback(
    async (h: { id?: string; fecha: string; titulo: string; nota: string }) => {
      if (!bebeId) return;
      await repo.guardarHito(bebeId, h);
      setHitos(await repo.hitos(bebeId));
    },
    [bebeId],
  );

  const borrarHito = useCallback(
    async (id: string) => {
      if (!bebeId) return;
      await repo.borrarHito(bebeId, id);
      setHitos((hs) => hs.filter((h) => h.id !== id));
    },
    [bebeId],
  );

  const conRecarga = useCallback(
    <A extends unknown[]>(fn: (bebeId: string, ...a: A) => Promise<void>, recargar: (bebeId: string) => Promise<void>) =>
      async (...a: A) => {
        if (!bebeId) return;
        await fn(bebeId, ...a);
        await recargar(bebeId);
      },
    [bebeId],
  );
  const recMed = useCallback(async (id: string) => setMediciones(await repo.mediciones(id)), []);
  const recVac = useCallback(async (id: string) => setVacunas(await repo.vacunas(id)), []);
  const recEx = useCallback(async (id: string) => setExamenes(await repo.examenes(id)), []);
  const recVex = useCallback(async (id: string) => setVacunasExtra(await repo.vacunasExtra(id)), []);
  const recCit = useCallback(async (id: string) => setCitas(await repo.citas(id)), []);
  const salud = useMemo(
    () => ({
      guardarMedicion: conRecarga(repo.guardarMedicion, recMed),
      borrarMedicion: conRecarga(repo.borrarMedicion, recMed),
      marcarVacunas: conRecarga(repo.marcarVacunas, recVac),
      guardarVacunaExtra: conRecarga(repo.guardarVacunaExtra, recVex),
      borrarVacunaExtra: conRecarga(repo.borrarVacunaExtra, recVex),
      guardarExamen: conRecarga(repo.guardarExamen, recEx),
      borrarExamen: conRecarga(repo.borrarExamen, recEx),
      guardarCita: conRecarga(repo.guardarCita, recCit),
      borrarCita: conRecarga(repo.borrarCita, recCit),
    }),
    [conRecarga, recMed, recVac, recVex, recEx, recCit],
  );

  const recargarSuenos = useCallback(async () => {
    if (bebeId) setSuenos(await repo.suenos(bebeId));
  }, [bebeId]);
  const accionSueno = useCallback(
    async (fn: (bebeId: string) => Promise<unknown>) => {
      if (!bebeId) return;
      try {
        await conCambio(() => fn(bebeId));
      } finally {
        await recargarSuenos().catch(() => {});
      }
    },
    [bebeId, conCambio, recargarSuenos],
  );
  const sueno = useMemo(
    () => ({
      iniciar: (en: Date) => accionSueno((b) => repo.iniciarSueno(b, en)),
      terminar: (en: Date) => accionSueno((b) => repo.terminarSueno(b, en)),
      guardar: (s: { id?: string; inicio: Date; fin: Date | null }) => accionSueno((b) => repo.guardarSueno(b, s)),
      borrar: (id: string) => accionSueno((b) => repo.borrarSueno(b, id)),
    }),
    [accionSueno],
  );

  const accionActividad = useCallback(
    async (fn: (bebeId: string) => Promise<unknown>) => {
      if (!bebeId) return;
      try {
        await conCambio(() => fn(bebeId));
      } finally {
        await repo
          .actividades(bebeId)
          .then(setActividades)
          .catch(() => {});
      }
    },
    [bebeId, conCambio],
  );
  const juego = useMemo(
    () => ({
      iniciar: (tipo: TipoActividad, en: Date) => accionActividad((b) => repo.iniciarActividad(b, tipo, en)),
      terminar: (en: Date) => accionActividad((b) => repo.terminarActividad(b, en)),
      guardar: (a: { id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string }) =>
        accionActividad((b) => repo.guardarActividad(b, a)),
      borrar: (id: string) => accionActividad((b) => repo.borrarActividad(b, id)),
    }),
    [accionActividad],
  );

  const recargarBebe = useCallback(() => {
    repo.bebe().then(setBebe).catch(fallo);
  }, [fallo]);

  return {
    bebe,
    bebes,
    cambiarBebe,
    crearBebe,
    tomas,
    porDia,
    error,
    sincronizado,
    suplementos,
    panales,
    panalesPorDia,
    hitos,
    mediciones,
    vacunas,
    vacunasExtra,
    examenes,
    citas,
    salud,
    suenos,
    sueno,
    actividades,
    juego,
    anotarPanal,
    borrarPanal,
    restaurarPanal,
    guardarHito,
    borrarHito,
    anotar,
    editar,
    borrar,
    restaurar,
    cambiarMeta,
    cambiarAvisoHoras,
    cambiarAvisoTurno,
    cambiarLimitePantalla,
    cambiarResumenHora,
    darDosis,
    deshacerDosis,
    guardarSuplemento,
    borrarSuplemento,
    recargarBebe,
  };
}

export { auth as authRepo, repo as lechitasRepo };
