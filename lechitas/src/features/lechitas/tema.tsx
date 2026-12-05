"use client";

import { useSyncExternalStore } from "react";
import { Check } from "lucide-react";
import { cn } from "@/lib/utils";

/** Temas de color. Los colores de cada uno viven en globals.css ([data-tema]). Se guarda por dispositivo. */
export const TEMAS = [
  { id: "rosado", nombre: "Rosado", color: "#e5577e" },
  { id: "lavanda", nombre: "Lavanda", color: "#8b6fd6" },
  { id: "menta", nombre: "Menta", color: "#24907f" },
  { id: "cielo", nombre: "Cielo", color: "#3279bb" },
  { id: "durazno", nombre: "Durazno", color: "#d96c3f" },
  { id: "grafito", nombre: "Grafito", color: "#4b5563" },
] as const;
export type IdTema = (typeof TEMAS)[number]["id"];

export const MODOS = [
  { id: "auto", nombre: "Automático" },
  { id: "claro", nombre: "Claro" },
  { id: "oscuro", nombre: "Oscuro" },
] as const;
export type Modo = (typeof MODOS)[number]["id"];

const CLAVE_TEMA = "michi-tema";
const CLAVE_MODO = "michi-modo";

/** Script que corre antes de pintar (en <head>) para que no parpadee el tema por defecto. */
export const SCRIPT_TEMA = `try{var d=document.documentElement,t=localStorage.getItem("${CLAVE_TEMA}"),m=localStorage.getItem("${CLAVE_MODO}");if(t&&t!=="rosado")d.dataset.tema=t;if(m==="claro"||m==="oscuro")d.dataset.modo=m}catch(e){}`;

const oyentes = new Set<() => void>();
const leer = (clave: string, defecto: string) => {
  try {
    return localStorage.getItem(clave) ?? defecto;
  } catch {
    return defecto;
  }
};

function aplicar(tema: IdTema, modo: Modo) {
  const d = document.documentElement;
  if (tema === "rosado") delete d.dataset.tema;
  else d.dataset.tema = tema;
  if (modo === "auto") delete d.dataset.modo;
  else d.dataset.modo = modo;
  // La barra del navegador / PWA toma el color de fondo del tema.
  const fondo = getComputedStyle(document.body).backgroundColor;
  document.querySelectorAll('meta[name="theme-color"]').forEach((m) => m.setAttribute("content", fondo));
  oyentes.forEach((f) => f());
}

function guardar(clave: string, valor: string) {
  try {
    localStorage.setItem(clave, valor);
  } catch {}
}

const suscribir = (f: () => void) => {
  oyentes.add(f);
  return () => oyentes.delete(f);
};

export function useTema() {
  const tema = useSyncExternalStore(suscribir, () => leer(CLAVE_TEMA, "rosado"), () => "rosado") as IdTema;
  const modo = useSyncExternalStore(suscribir, () => leer(CLAVE_MODO, "auto"), () => "auto") as Modo;
  return {
    tema,
    modo,
    cambiarTema: (t: IdTema) => {
      guardar(CLAVE_TEMA, t);
      aplicar(t, modo);
    },
    cambiarModo: (m: Modo) => {
      guardar(CLAVE_MODO, m);
      aplicar(tema, m);
    },
  };
}

/** Selector para Ajustes: círculos de color + modo claro/oscuro. */
export function SelectorTema() {
  const { tema, modo, cambiarTema, cambiarModo } = useTema();
  return (
    <div className="grid gap-3">
      <div className="grid grid-cols-6 gap-2" role="radiogroup" aria-label="Color de la app">
        {TEMAS.map((t) => (
          <button
            key={t.id}
            role="radio"
            aria-checked={tema === t.id}
            onClick={() => cambiarTema(t.id)}
            className="grid cursor-pointer justify-items-center gap-1 text-xs font-bold text-muted-foreground"
          >
            <span
              className={cn(
                "grid size-10 place-items-center rounded-full text-white ring-offset-2 ring-offset-background",
                tema === t.id && "ring-2 ring-foreground",
              )}
              style={{ background: t.color }}
            >
              {tema === t.id && <Check className="size-5" />}
            </span>
            {t.nombre}
          </button>
        ))}
      </div>
      <div className="grid grid-cols-3 gap-1 rounded-xl bg-muted p-1" role="radiogroup" aria-label="Modo">
        {MODOS.map((m) => (
          <button
            key={m.id}
            role="radio"
            aria-checked={modo === m.id}
            onClick={() => cambiarModo(m.id)}
            className={cn(
              "cursor-pointer rounded-lg py-1.5 text-sm font-extrabold",
              modo === m.id ? "bg-card text-foreground shadow-sm" : "text-muted-foreground",
            )}
          >
            {m.nombre}
          </button>
        ))}
      </div>
    </div>
  );
}
