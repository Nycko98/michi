"use client";

import dynamic from "next/dynamic";
import { Cargando } from "@/features/lechitas/logo";

export const AltaCliente = dynamic(() => import("@/features/lechitas/alta").then((m) => m.Alta), {
  ssr: false,
  loading: () => <Cargando />,
});
