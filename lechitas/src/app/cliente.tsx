"use client";

import dynamic from "next/dynamic";

// Todo depende de la sesión y la hora del teléfono: se renderiza solo en el cliente.
const App = dynamic(() => import("@/features/lechitas/app").then((m) => m.LechitasApp), {
  ssr: false,
  loading: () => <main className="grid min-h-dvh place-items-center text-muted-foreground">Cargando…</main>,
});

export function Cliente({ tabInicial }: { tabInicial?: "bolso" | "resumen" }) {
  return <App tabInicial={tabInicial} />;
}
