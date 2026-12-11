import type { Metadata } from "next";
import { Cliente } from "../cliente";

export const metadata: Metadata = { title: "Diario" };

export default function Page() {
  return <Cliente tabInicial="diario" />;
}
