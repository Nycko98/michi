import type { Bebe, CambiosToma, NuevaToma, Toma } from "@/domain/toma";

export type Cuidador = { userId: string; nombre: string | null };

/** Puerto de persistencia. La UI y los casos de uso solo conocen esta interfaz. */
export interface LechitasRepositorio {
  aceptarInvitaciones(): Promise<void>;
  misBebes(): Promise<Bebe[]>;
  tomas(bebeId: string): Promise<Toma[]>;
  anotar(t: NuevaToma): Promise<Toma>;
  editar(id: string, cambios: CambiosToma): Promise<Toma>;
  borrar(id: string): Promise<void>;
  restaurar(t: Toma): Promise<Toma>;
  cambiarMeta(bebeId: string, metaMl: number): Promise<void>;
  cuidadores(bebeId: string): Promise<Cuidador[]>;
  cambiarMiNombre(bebeId: string, nombre: string): Promise<void>;
  invitaciones(bebeId: string): Promise<string[]>;
  invitar(bebeId: string, email: string): Promise<void>;
  quitarInvitacion(bebeId: string, email: string): Promise<void>;
  /** Avisa cuando otra persona cambia tomas. Devuelve función para cancelar. */
  escucharCambios(bebeId: string, alCambiar: () => void): () => void;
}
