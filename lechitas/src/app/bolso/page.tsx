import type { Metadata } from "next";
import { Cliente } from "../cliente";

export const metadata: Metadata = { title: "Bolso de Michi" };

// Link directo a la lista del bolso (para usar en un recordatorio "al salir de casa").
export default function Page() {
  return <Cliente tabInicial="bolso" />;
}
