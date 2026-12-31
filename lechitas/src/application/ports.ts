import type {
  Actividad,
  TipoActividad,
  Bebe,
  Sueno,
  Cita,
  DetalleCaca,
  Hito,
  Medicion,
  Panal,
  TipoPanal,
  Toma,
  Vacuna,
  VacunaExtra,
  Examen,
  EntradaDiario,
} from "@/domain/toma";

export type Miembro = { id: string; nombre: string };
export type BebeFamilia = Bebe & { miembros: Miembro[]; avisoTomasHoras: number; avisoTurno: number; limitePantalla: number; resumenHora: number | null };

export type ResumenDia = {
  dia: string;
  metaMl: number;
  tomas: { n: number; ml: number };
  panales: { n: number; pipi: number; caca: number };
  sueno: { n: number; min: number };
  juegos: { tipo: string; n: number; min: number }[];
  suplementos: { nombre: string; dado: boolean; por: string | null; en: string | null }[];
  hitos: string[];
  miembros: {
    id: string;
    nombre: string;
    tomas: number;
    ml: number;
    panales: number;
    cacas: number;
    suenos: number;
    suenoMin: number;
    juegos: number;
    actividades: { tipo: string; n: number; min: number }[];
    dosis: number;
    suplementos: string[];
    hitos: string[];
  }[];
};
export type ItemBolso = { id: string; texto: string; marcado: boolean; marcadoPor: string | null };
export type AccionBolso = "marcar" | "desmarcar" | "agregar" | "renombrar" | "borrar" | "reiniciar";
export type DatosToma = { id: string; tomadaEn: Date; ml: number; aprox: boolean };
export type Suplemento = {
  id: string;
  nombre: string;
  dosis: string;
  activo: boolean;
  horaAviso: string;
  horaLimite: string;
  dadoEn: Date | null;
  dadoPor: string | null;
  historial: string[];
};
export type DatosSuplemento = { id?: string; nombre: string; dosis: string; horaAviso: string; horaLimite: string; activo: boolean };

/** Puerto de datos de Lechitas. */
export interface LechitasRepositorio {
  bebe(): Promise<BebeFamilia | null>;
  bebes(): Promise<BebeFamilia[]>;
  crearBebe(nombre: string, nacimiento: string | null, zona: string | null): Promise<BebeFamilia>;
  tomas(bebeId: string): Promise<Toma[]>;
  guardar(bebeId: string, t: DatosToma, nueva?: boolean): Promise<Toma>;
  borrar(bebeId: string, id: string): Promise<void>;
  cambiarMeta(bebeId: string, metaMl: number): Promise<void>;
  cambiarAvisoHoras(bebeId: string, horas: number): Promise<void>;
  cambiarAvisoTurno(bebeId: string, n: number): Promise<void>;
  cambiarLimitePantalla(bebeId: string, min: number): Promise<void>;
  cambiarResumenHora(bebeId: string, hora: number | null): Promise<void>;
  resumen(bebeId: string, dia: string): Promise<ResumenDia>;
  suplementos(bebeId: string): Promise<Suplemento[]>;
  darDosis(bebeId: string, id: string): Promise<void>;
  deshacerDosis(bebeId: string, id: string): Promise<void>;
  guardarSuplemento(bebeId: string, s: DatosSuplemento): Promise<void>;
  borrarSuplemento(bebeId: string, id: string): Promise<void>;
  panales(bebeId: string): Promise<Panal[]>;
  guardarPanal(bebeId: string, p: { id: string; cambiadoEn: Date; tipo: TipoPanal } & DetalleCaca, nueva?: boolean): Promise<Panal>;
  borrarPanal(bebeId: string, id: string): Promise<void>;
  hitos(bebeId: string): Promise<Hito[]>;
  guardarHito(bebeId: string, h: { id?: string; fecha: string; titulo: string; nota: string }): Promise<void>;
  borrarHito(bebeId: string, id: string): Promise<void>;
  mediciones(bebeId: string): Promise<Medicion[]>;
  guardarMedicion(bebeId: string, m: Omit<Medicion, "id"> & { id?: string }): Promise<void>;
  borrarMedicion(bebeId: string, id: string): Promise<void>;
  vacunas(bebeId: string): Promise<Vacuna[]>;
  marcarVacunas(bebeId: string, codigos: string[], fecha: string | null): Promise<void>;
  vacunasExtra(bebeId: string): Promise<VacunaExtra[]>;
  guardarVacunaExtra(bebeId: string, v: Omit<VacunaExtra, "id" | "registradoPor"> & { id?: string }): Promise<void>;
  borrarVacunaExtra(bebeId: string, id: string): Promise<void>;
  examenes(bebeId: string): Promise<Examen[]>;
  guardarExamen(bebeId: string, e: Omit<Examen, "id" | "registradoPor"> & { id?: string }): Promise<void>;
  borrarExamen(bebeId: string, id: string): Promise<void>;
  diario(bebeId: string): Promise<EntradaDiario[]>;
  guardarDiario(bebeId: string, e: Omit<EntradaDiario, "id" | "registradoPor"> & { id?: string }): Promise<void>;
  borrarDiario(bebeId: string, id: string): Promise<void>;
  citas(bebeId: string): Promise<Cita[]>;
  guardarCita(bebeId: string, c: Omit<Cita, "id"> & { id?: string }): Promise<void>;
  borrarCita(bebeId: string, id: string): Promise<void>;
  suenos(bebeId: string): Promise<Sueno[]>;
  iniciarSueno(bebeId: string, en: Date): Promise<Sueno>;
  terminarSueno(bebeId: string, en: Date): Promise<Sueno>;
  guardarSueno(bebeId: string, s: { id?: string; inicio: Date; fin: Date | null }): Promise<Sueno>;
  borrarSueno(bebeId: string, id: string): Promise<void>;
  actividades(bebeId: string): Promise<Actividad[]>;
  iniciarActividad(bebeId: string, tipo: TipoActividad, en: Date): Promise<void>;
  terminarActividad(bebeId: string, en: Date): Promise<void>;
  guardarActividad(bebeId: string, a: { id?: string; tipo: TipoActividad; inicio: Date; fin: Date | null; nota: string }): Promise<void>;
  borrarActividad(bebeId: string, id: string): Promise<void>;
  bolso(bebeId: string): Promise<ItemBolso[]>;
  accionBolso(bebeId: string, accion: AccionBolso, id?: string, texto?: string): Promise<void>;
  cambiarMiNombre(nombre: string): Promise<void>;
}

export type Yo = { id: string; usuario: string; nombre: string; sesionId: string; tienePasskey: boolean };
export type SesionActiva = {
  id: string;
  metodo: string;
  dispositivo: string | null;
  ip: string | null;
  creada: string;
  ultimo_uso: string;
  actual: boolean;
};
export type Passkey = { id: string; nombre: string; creada: string; ultimo_uso: string | null };

/** Puerto de autenticación: usuario + contraseña, passkeys y sesiones. */
export interface AuthRepositorio {
  yo(): Promise<Yo | null>;
  login(usuario: string, password: string): Promise<void>;
  loginPasskey(): Promise<void>;
  logout(): Promise<void>;
  registrarPasskey(): Promise<void>;
  passkeys(): Promise<Passkey[]>;
  borrarPasskey(id: string): Promise<void>;
  sesiones(): Promise<SesionActiva[]>;
  cerrarSesion(id: string): Promise<void>;
  cambiarPassword(actual: string, nueva: string): Promise<void>;
  /** Un miembro le fija una nueva contraseña a otro de su familia (p. ej. si la olvidó). */
  restablecerPassword(objetivoId: string, nueva: string): Promise<void>;
  altaInfo(token: string): Promise<{ nombre: string; bebe: string } | null>;
  alta(token: string, usuario: string, password: string): Promise<void>;
}
