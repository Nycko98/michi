import type { Metadata } from "next";
import { AltaCliente } from "./cliente";

export const metadata: Metadata = { title: "Crear cuenta · Michi", robots: { index: false } };

export default function Page() {
  return <AltaCliente />;
}
