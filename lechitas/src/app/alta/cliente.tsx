"use client";

import dynamic from "next/dynamic";

export const AltaCliente = dynamic(() => import("@/features/lechitas/alta").then((m) => m.Alta), {
  ssr: false,
  loading: () => <main className="grid min-h-dvh place-items-center text-muted-foreground">Cargando…</main>,
});
