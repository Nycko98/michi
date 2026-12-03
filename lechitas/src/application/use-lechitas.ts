"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { supabase } from "@/infrastructure/supabase-client";
import { supabaseLechitas as repo } from "@/infrastructure/supabase-lechitas";
import { agruparPorDia, validarMl, type Bebe, type CambiosToma, type Toma } from "@/domain/toma";

export type EstadoSesion = "cargando" | "fuera" | "dentro";

export function useSesion() {
  const [session, setSession] = useState<Session | null>(null);
  const [estado, setEstado] = useState<EstadoSesion>("cargando");

  useEffect(() => {
    const sb = supabase();
    sb.auth.getSession().then(({ data }) => {
      setSession(data.session);
      setEstado(data.session ? "dentro" : "fuera");
    });
    const { data } = sb.auth.onAuthStateChange((_e, s) => {
      setSession(s);
      setEstado(s ? "dentro" : "fuera");
    });
    return () => data.subscription.unsubscribe();
  }, []);

  const enviarLink = useCallback(async (email: string) => {
    const { error } = await supabase().auth.signInWithOtp({
      email: email.trim().toLowerCase(),
      options: { emailRedirectTo: `${window.location.origin}/`, shouldCreateUser: true },
    });
    if (error) {
      if (/rate limit/i.test(error.message))
        throw new Error("Se enviaron demasiados correos en la última hora. Espera un rato y vuelve a intentar.");
      throw new Error(error.message);
    }
  }, []);

  const salir = useCallback(() => supabase().auth.signOut(), []);

  return { session, estado, enviarLink, salir };
}

export function useLechitas(userId: string | undefined) {
  const [bebes, setBebes] = useState<Bebe[] | null>(null);
  const [tomas, setTomas] = useState<Toma[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [sincronizado, setSincronizado] = useState(false);
  const bebe = bebes?.[0] ?? null;
  const recargando = useRef(false);

  // Al entrar: acepta invitaciones del correo y carga el bebé.
  useEffect(() => {
    if (!userId) return;
    let vivo = true;
    (async () => {
      try {
        await repo.aceptarInvitaciones();
        const b = await repo.misBebes();
        if (vivo) setBebes(b);
      } catch (e) {
        if (vivo) setError((e as Error).message);
      }
    })();
    return () => {
      vivo = false;
    };
  }, [userId]);

  const recargar = useCallback(async () => {
    if (!bebe || recargando.current) return;
    recargando.current = true;
    try {
      setTomas(await repo.tomas(bebe.id));
      setSincronizado(true);
      setError(null);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      recargando.current = false;
    }
  }, [bebe]);

  useEffect(() => {
    if (!bebe) return;
    let vivo = true;
    repo
      .tomas(bebe.id)
      .then((ts) => {
        if (!vivo) return;
        setTomas(ts);
        setSincronizado(true);
      })
      .catch((e: Error) => vivo && setError(e.message));
    const off = repo.escucharCambios(bebe.id, () => recargar());
    const alVolver = () => document.visibilityState === "visible" && recargar();
    document.addEventListener("visibilitychange", alVolver);
    return () => {
      vivo = false;
      off();
      document.removeEventListener("visibilitychange", alVolver);
    };
  }, [bebe, recargar]);

  const porDia = useMemo(() => agruparPorDia(tomas, bebe?.zonaHoraria ?? "America/Santiago"), [tomas, bebe]);

  const anotar = useCallback(
    async (tomadaEn: Date, ml: number, aprox: boolean) => {
      if (!bebe) return;
      const invalido = validarMl(ml);
      if (invalido) throw new Error(invalido);
      const tmp: Toma = { id: `tmp-${Date.now()}`, bebeId: bebe.id, tomadaEn, ml, aprox, registradoPor: userId ?? null };
      setTomas((ts) => [...ts, tmp]);
      try {
        const real = await repo.anotar({ bebeId: bebe.id, tomadaEn, ml, aprox });
        setTomas((ts) => ts.map((t) => (t.id === tmp.id ? real : t)));
      } catch (e) {
        setTomas((ts) => ts.filter((t) => t.id !== tmp.id));
        throw e;
      }
    },
    [bebe, userId],
  );

  const editar = useCallback(async (id: string, cambios: CambiosToma) => {
    if (cambios.ml !== undefined) {
      const invalido = validarMl(cambios.ml);
      if (invalido) throw new Error(invalido);
    }
    const real = await repo.editar(id, cambios);
    setTomas((ts) => ts.map((t) => (t.id === id ? real : t)));
  }, []);

  const borrar = useCallback(async (t: Toma) => {
    setTomas((ts) => ts.filter((x) => x.id !== t.id));
    try {
      await repo.borrar(t.id);
    } catch (e) {
      setTomas((ts) => [...ts, t]);
      throw e;
    }
  }, []);

  const restaurar = useCallback(async (t: Toma) => {
    const real = await repo.restaurar(t);
    setTomas((ts) => [...ts.filter((x) => x.id !== t.id), real]);
  }, []);

  const cambiarMeta = useCallback(
    async (metaMl: number) => {
      if (!bebe) return;
      await repo.cambiarMeta(bebe.id, metaMl);
      setBebes((bs) => bs?.map((b) => (b.id === bebe.id ? { ...b, metaMl } : b)) ?? null);
    },
    [bebe],
  );

  return { bebes, bebe, tomas, porDia, error, sincronizado, anotar, editar, borrar, restaurar, cambiarMeta, recargar };
}

export { repo as lechitasRepo };
