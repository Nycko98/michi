import type { Metadata } from "next";
import { Cliente } from "../cliente";

export const metadata: Metadata = { title: "Bolso de Michi" };

// Link directo a la lista de cosas para salir con Michi.
export default function Page() {
  return <Cliente tabInicial="bolso" />;
}
