import type { Metadata } from "next";
import { Cliente } from "../cliente";

export const metadata: Metadata = { title: "Resumen del día" };

// Lo abre la notificación del resumen diario.
export default function Page() {
  return <Cliente tabInicial="resumen" />;
}
