"use client";

import dynamic from "next/dynamic";
import { Cargando } from "@/features/lechitas/logo";

// Todo depende de la sesión y la hora del teléfono: se renderiza solo en el cliente.
const App = dynamic(() => import("@/features/lechitas/app").then((m) => m.LechitasApp), {
  ssr: false,
  loading: () => <Cargando />,
});

export function Cliente({ tabInicial }: { tabInicial?: "bolso" | "resumen" | "diario" }) {
  return <App tabInicial={tabInicial} />;
}
