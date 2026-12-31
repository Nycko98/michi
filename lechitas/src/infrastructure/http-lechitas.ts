import { startAuthentication, startRegistration, WebAuthnError } from "@simplewebauthn/browser";
import type { AuthRepositorio, BebeFamilia, LechitasRepositorio, ResumenDia } from "@/application/ports";
import type { Actividad, Cita, Sueno, ColorCaca, Consistencia, Hito, Medicion, Panal, TipoPanal, Toma, Vacuna, VacunaExtra, Examen, EntradaDiario } from "@/domain/toma";

export class SesionExpirada extends Error {}

async function api<T>(url: string, init?: RequestInit & { body?: string }): Promise<T> {
  const r = await fetch(url, {
    ...init,
    headers: init?.body ? { "content-type": "application/json" } : undefined,
    cache: "no-store",
  });
  const data = await r.json().catch(() => ({}));
  if (r.status === 401 && url !== "/api/auth/login" && !url.startsWith("/api/auth/passkey"))
    throw new SesionExpirada(data.error ?? "Sesión expirada");
  if (!r.ok) throw new Error(data.error ?? "Algo falló. Intenta de nuevo.");
  return data as T;
}
const enviar = (method: string, body?: unknown): RequestInit & { body?: string } => ({
  method,
  body: body === undefined ? undefined : JSON.stringify(body),
});

type FilaQuien = { hecho_por?: string | null; hecho_por_nombre?: string | null };
const aQuien = (f: FilaQuien) => ({ hechoPor: f.hecho_por ?? null, hechoPorNombre: f.hecho_por_nombre ?? null });

type FilaToma = { id: string; tomada_en: string; ml: number; aprox: boolean; registrado_por: string | null } & FilaQuien;
const aToma = (bebeId: string, r: FilaToma): Toma => ({
  id: r.id,
  bebeId,
  tomadaEn: new Date(r.tomada_en),
  ml: r.ml,
  aprox: r.aprox,
  registradoPor: r.registrado_por,
  ...aQuien(r),
});

type FilaBebe = {
  id: string;
  nombre: string;
  nacimiento: string | null;
  meta_ml: number;
  zona_horaria: string;
  aviso_tomas_horas: number;
  aviso_turno: number;
  limite_pantalla: number;
  resumen_hora: number | null;
  miembros: { id: string; nombre: string }[] | null;
};

type FilaPanal = { id: string; cambiado_en: string; tipo: TipoPanal; registrado_por: string | null } & {
  consistencia: Consistencia | null;
  color: ColorCaca | null;
  mucosidad: boolean;
} & FilaQuien;
const aPanal = (bebeId: string, f: FilaPanal): Panal => ({
  id: f.id,
  bebeId,
  cambiadoEn: new Date(f.cambiado_en),
  tipo: f.tipo,
  registradoPor: f.registrado_por,
  consistencia: f.consistencia ?? null,
  color: f.color ?? null,
  mucosidad: !!f.mucosidad,
  ...aQuien(f),
});

type FilaSueno = { id: string; inicio: string; fin: string | null; registrado_por: string | null } & FilaQuien;
const aSueno = (f: FilaSueno): Sueno => ({
  id: f.id,
  inicio: new Date(f.inicio),
  fin: f.fin ? new Date(f.fin) : null,
  registradoPor: f.registrado_por,
  ...aQuien(f),
});

type FilaSuplemento = {
  id: string;
  nombre: string;
  dosis: string;
  activo: boolean;
  hora_aviso: string;
  hora_limite: string;
  dado_en: string | null;
  dado_por: string | null;
  historial: string[];
};

const aBebe = (b: FilaBebe): BebeFamilia => ({
  id: b.id,
  nombre: b.nombre,
  nacimiento: b.nacimiento,
  metaMl: b.meta_ml,
  zonaHoraria: b.zona_horaria,
  avisoTomasHoras: Number(b.aviso_tomas_horas),
  avisoTurno: Number(b.aviso_turno ?? 3),
  limitePantalla: Number(b.limite_pantalla ?? 0),
  resumenHora: b.resumen_hora === undefined ? 22 : b.resumen_hora,
  miembros: b.miembros ?? [],
});

export const httpLechitas: LechitasRepositorio = {
  async bebe() {
    const b = await api<FilaBebe | null>("/api/datos/bebe");
    return b ? aBebe(b) : null;
  },
  async bebes() {
    return (await api<FilaBebe[]>("/api/datos/bebes")).map(aBebe);
  },
  async crearBebe(nombre, nacimiento, zona) {
    return aBebe(await api<FilaBebe>("/api/datos/bebes", enviar("POST", { nombre, nacimiento, zona })));
  },
  async tomas(bebeId) {
    const filas = await api<FilaToma[]>(`/api/datos/tomas?bebe=${bebeId}`);
    return filas.map((f) => aToma(bebeId, f));
  },
  async guardar(bebeId, t, nueva = false) {
    const f = await api<FilaToma>(
      "/api/datos/tomas",
      enviar("POST", { bebeId, id: t.id, tomadaEn: t.tomadaEn.toISOString(), ml: t.ml, aprox: t.aprox, nueva }),
    );
    return aToma(bebeId, f);
  },
  async borrar(bebeId, id) {
    await api(`/api/datos/tomas?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async cambiarMeta(bebeId, metaMl) {
    await api("/api/datos/bebe", enviar("PATCH", { bebeId, metaMl }));
  },
  async cambiarAvisoTurno(bebeId, n) {
    await api("/api/datos/bebe", enviar("PATCH", { bebeId, avisoTurno: n }));
  },
  async cambiarResumenHora(bebeId, hora) {
    await api("/api/datos/bebe", enviar("PATCH", { bebeId, resumenHora: hora }));
  },
  async resumen(bebeId, dia) {
    type Fila = Omit<ResumenDia, "metaMl" | "miembros"> & {
      meta_ml: number;
      miembros: (Omit<ResumenDia["miembros"][number], "suenoMin"> & { sueno_min: number })[];
    };
    const r = await api<Fila>(`/api/datos/resumen?bebe=${bebeId}&dia=${dia}`);
    return { ...r, metaMl: r.meta_ml, miembros: r.miembros.map((m) => ({ ...m, suenoMin: m.sueno_min ?? 0 })) };
  },
  async cambiarLimitePantalla(bebeId, min) {
    await api("/api/datos/bebe", enviar("PATCH", { bebeId, limitePantalla: min }));
  },
  async cambiarAvisoHoras(bebeId, horas) {
    await api("/api/datos/bebe", enviar("PATCH", { bebeId, avisoHoras: horas }));
  },
  async suplementos(bebeId) {
    const filas = await api<FilaSuplemento[]>(`/api/datos/suplementos?bebe=${bebeId}`);
    return filas.map((f) => ({
      id: f.id,
      nombre: f.nombre,
      dosis: f.dosis,
      activo: f.activo,
      horaAviso: f.hora_aviso,
      horaLimite: f.hora_limite,
      dadoEn: f.dado_en ? new Date(f.dado_en) : null,
      dadoPor: f.dado_por,
      historial: f.historial ?? [],
    }));
  },
  async darDosis(bebeId, id) {
    await api("/api/datos/suplementos", enviar("POST", { bebeId, id, accion: "dar" }));
  },
  async deshacerDosis(bebeId, id) {
    await api("/api/datos/suplementos", enviar("POST", { bebeId, id, accion: "deshacer" }));
  },
  async guardarSuplemento(bebeId, s) {
    await api("/api/datos/suplementos", enviar("PUT", { bebeId, ...s }));
  },
  async borrarSuplemento(bebeId, id) {
    await api(`/api/datos/suplementos?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async panales(bebeId) {
    const filas = await api<FilaPanal[]>(`/api/datos/panales?bebe=${bebeId}`);
    return filas.map((f) => aPanal(bebeId, f));
  },
  async guardarPanal(bebeId, p, nueva = false) {
    const f = await api<FilaPanal>(
      "/api/datos/panales",
      enviar("POST", {
        bebeId,
        id: p.id,
        cambiadoEn: p.cambiadoEn.toISOString(),
        tipo: p.tipo,
        consistencia: p.consistencia,
        color: p.color,
        mucosidad: p.mucosidad,
        nueva,
      }),
    );
    return aPanal(bebeId, f);
  },
  async borrarPanal(bebeId, id) {
    await api(`/api/datos/panales?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async hitos(bebeId) {
    const filas = await api<{ id: string; fecha: string; titulo: string; nota: string; registrado_por: string | null }[]>(
      `/api/datos/hitos?bebe=${bebeId}`,
    );
    return filas.map((f): Hito => ({ id: f.id, fecha: f.fecha, titulo: f.titulo, nota: f.nota, registradoPor: f.registrado_por }));
  },
  async guardarHito(bebeId, h) {
    await api("/api/datos/hitos", enviar("POST", { bebeId, ...h }));
  },
  async borrarHito(bebeId, id) {
    await api(`/api/datos/hitos?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async mediciones(bebeId) {
    const f = await api<
      {
        id: string;
        fecha: string;
        peso_g: number | null;
        talla_cm: string | number | null;
        cabeza_cm: string | number | null;
        nota: string;
      }[]
    >(`/api/datos/mediciones?bebe=${bebeId}`);
    const num = (x: string | number | null) => (x === null ? null : Number(x));
    return f.map((m): Medicion => ({
      id: m.id,
      fecha: m.fecha,
      pesoG: m.peso_g,
      tallaCm: num(m.talla_cm),
      cabezaCm: num(m.cabeza_cm),
      nota: m.nota,
    }));
  },
  async guardarMedicion(bebeId, m) {
    await api("/api/datos/mediciones", enviar("POST", { bebeId, ...m }));
  },
  async borrarMedicion(bebeId, id) {
    await api(`/api/datos/mediciones?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async vacunas(bebeId) {
    const f = await api<
      { codigo: string; meses: number; nombre: string; detalle: string; fecha_sugerida: string; puesta_en: string | null }[]
    >(`/api/datos/vacunas?bebe=${bebeId}`);
    return f.map((v): Vacuna => ({
      codigo: v.codigo,
      meses: v.meses,
      nombre: v.nombre,
      detalle: v.detalle,
      fechaSugerida: v.fecha_sugerida,
      puestaEn: v.puesta_en,
    }));
  },
  async marcarVacunas(bebeId, codigos, fecha) {
    await api("/api/datos/vacunas", enviar("POST", { bebeId, codigos, fecha }));
  },
  async vacunasExtra(bebeId) {
    const f = await api<
      { id: string; nombre: string; dosis: string; fecha: string; puesta: boolean; nota: string; registrado_por: string | null }[]
    >(`/api/datos/vacunas-extra?bebe=${bebeId}`);
    return f.map((v): VacunaExtra => ({ ...v, registradoPor: v.registrado_por }));
  },
  async guardarVacunaExtra(bebeId, v) {
    await api("/api/datos/vacunas-extra", enviar("POST", { bebeId, ...v }));
  },
  async borrarVacunaExtra(bebeId, id) {
    await api(`/api/datos/vacunas-extra?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async examenes(bebeId) {
    const f = await api<
      { id: string; nombre: string; fecha: string; realizado: boolean; resultado: string; nota: string; registrado_por: string | null }[]
    >(`/api/datos/examenes?bebe=${bebeId}`);
    return f.map((e): Examen => ({ ...e, registradoPor: e.registrado_por }));
  },
  async guardarExamen(bebeId, e) {
    await api("/api/datos/examenes", enviar("POST", { bebeId, ...e }));
  },
  async borrarExamen(bebeId, id) {
    await api(`/api/datos/examenes?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async diario(bebeId) {
    const f = await api<
      {
        id: string;
        fecha: string;
        hora: string | null;
        etiquetas: string[];
        que_paso: string;
        que_funciono: string;
        registrado_por: string | null;
      }[]
    >(`/api/datos/diario?bebe=${bebeId}`);
    return f.map(
      (e): EntradaDiario => ({
        id: e.id,
        fecha: e.fecha,
        hora: e.hora,
        etiquetas: e.etiquetas ?? [],
        quePaso: e.que_paso,
        queFunciono: e.que_funciono,
        registradoPor: e.registrado_por,
      }),
    );
  },
  async guardarDiario(bebeId, e) {
    await api("/api/datos/diario", enviar("POST", { bebeId, ...e }));
  },
  async borrarDiario(bebeId, id) {
    await api(`/api/datos/diario?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async citas(bebeId) {
    const f = await api<{ id: string; fecha_hora: string; titulo: string; lugar: string; nota: string }[]>(
      `/api/datos/citas?bebe=${bebeId}`,
    );
    return f.map((c): Cita => ({ id: c.id, fechaHora: new Date(c.fecha_hora), titulo: c.titulo, lugar: c.lugar, nota: c.nota }));
  },
  async guardarCita(bebeId, c) {
    await api("/api/datos/citas", enviar("POST", { bebeId, ...c, fechaHora: c.fechaHora.toISOString() }));
  },
  async borrarCita(bebeId, id) {
    await api(`/api/datos/citas?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async suenos(bebeId) {
    return (await api<FilaSueno[]>(`/api/datos/suenos?bebe=${bebeId}`)).map(aSueno);
  },
  async iniciarSueno(bebeId, en) {
    return aSueno(await api<FilaSueno>("/api/datos/suenos", enviar("POST", { bebeId, accion: "iniciar", en: en.toISOString() })));
  },
  async terminarSueno(bebeId, en) {
    return aSueno(await api<FilaSueno>("/api/datos/suenos", enviar("POST", { bebeId, accion: "terminar", en: en.toISOString() })));
  },
  async guardarSueno(bebeId, s) {
    return aSueno(
      await api<FilaSueno>(
        "/api/datos/suenos",
        enviar("POST", { bebeId, accion: "guardar", id: s.id, inicio: s.inicio.toISOString(), fin: s.fin ? s.fin.toISOString() : null }),
      ),
    );
  },
  async borrarSueno(bebeId, id) {
    await api(`/api/datos/suenos?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async actividades(bebeId) {
    const f = await api<
      { id: string; tipo: Actividad["tipo"]; inicio: string; fin: string | null; nota: string; registrado_por: string | null }[]
    >(`/api/datos/actividades?bebe=${bebeId}`);
    return f.map((a): Actividad => ({
      id: a.id,
      tipo: a.tipo,
      inicio: new Date(a.inicio),
      fin: a.fin ? new Date(a.fin) : null,
      nota: a.nota,
      registradoPor: a.registrado_por,
    }));
  },
  async iniciarActividad(bebeId, tipo, en) {
    await api("/api/datos/actividades", enviar("POST", { bebeId, accion: "iniciar", tipo, en: en.toISOString() }));
  },
  async terminarActividad(bebeId, en) {
    await api("/api/datos/actividades", enviar("POST", { bebeId, accion: "terminar", en: en.toISOString() }));
  },
  async guardarActividad(bebeId, a) {
    await api(
      "/api/datos/actividades",
      enviar("POST", {
        bebeId,
        accion: "guardar",
        id: a.id,
        tipo: a.tipo,
        inicio: a.inicio.toISOString(),
        fin: a.fin ? a.fin.toISOString() : null,
        nota: a.nota,
      }),
    );
  },
  async borrarActividad(bebeId, id) {
    await api(`/api/datos/actividades?bebe=${bebeId}&id=${id}`, enviar("DELETE"));
  },
  async bolso(bebeId) {
    const f = await api<{ id: string; texto: string; marcado: boolean; marcado_por: string | null }[]>(`/api/datos/bolso?bebe=${bebeId}`);
    return f.map((x) => ({ id: x.id, texto: x.texto, marcado: x.marcado, marcadoPor: x.marcado_por }));
  },
  async accionBolso(bebeId, accion, id, texto) {
    await api("/api/datos/bolso", enviar("POST", { bebeId, accion, id, texto }));
  },
  async cambiarMiNombre(nombre) {
    await api("/api/datos/nombre", enviar("POST", { nombre }));
  },
};

function errorPasskey(e: unknown): never {
  if (e instanceof WebAuthnError && e.code === "ERROR_AUTHENTICATOR_PREVIOUSLY_REGISTERED")
    throw new Error("Este dispositivo ya tiene Face ID activado para tu cuenta.");
  if (e instanceof Error && (e.name === "NotAllowedError" || e.name === "AbortError")) throw new Error("Se canceló.");
  throw e instanceof Error ? e : new Error("No se pudo usar Face ID.");
}

export const httpAuth: AuthRepositorio = {
  async yo() {
    try {
      return await api("/api/auth/yo");
    } catch (e) {
      if (e instanceof SesionExpirada) return null;
      throw e;
    }
  },
  async login(usuario, password) {
    await api("/api/auth/login", enviar("POST", { usuario, password }));
  },
  async loginPasskey() {
    const opciones = await api<Parameters<typeof startAuthentication>[0]["optionsJSON"]>("/api/auth/passkey/login");
    const resp = await startAuthentication({ optionsJSON: opciones }).catch(errorPasskey);
    await api("/api/auth/passkey/login", enviar("POST", resp));
  },
  async logout() {
    await api("/api/auth/logout", enviar("POST"));
  },
  async registrarPasskey() {
    const opciones = await api<Parameters<typeof startRegistration>[0]["optionsJSON"]>("/api/auth/passkey/registro");
    const resp = await startRegistration({ optionsJSON: opciones }).catch(errorPasskey);
    await api("/api/auth/passkey/registro", enviar("POST", resp));
  },
  passkeys: () => api("/api/auth/passkeys"),
  async borrarPasskey(id) {
    await api(`/api/auth/passkeys?id=${encodeURIComponent(id)}`, enviar("DELETE"));
  },
  sesiones: () => api("/api/auth/sesiones"),
  async cerrarSesion(id) {
    await api(`/api/auth/sesiones?id=${id}`, enviar("DELETE"));
  },
  async cambiarPassword(actual, nueva) {
    await api("/api/auth/password", enviar("POST", { actual, nueva }));
  },
  async restablecerPassword(objetivoId, nueva) {
    await api("/api/auth/reset", enviar("POST", { objetivoId, nueva }));
  },
  async altaInfo(token) {
    try {
      return await api(`/api/auth/alta?t=${encodeURIComponent(token)}`);
    } catch {
      return null;
    }
  },
  async alta(token, usuario, password) {
    await api("/api/auth/alta", enviar("POST", { token, usuario, password }));
  },
};
