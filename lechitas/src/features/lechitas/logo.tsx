import { cn } from "@/lib/utils";

/** Logo de Michi: M con corazón (mismo dibujo que el ícono de la app). `animado`: la M se dibuja y el corazón late. */
export function Logo({ className = "mx-auto size-20", animado = false }: { className?: string; animado?: boolean }) {
  return (
    <svg viewBox="0 0 512 512" className={cn(className, animado && "logo-animado")} role="img" aria-label="Michi">
      <rect width="512" height="512" rx="112" fill="var(--primary)" />
      <path
        className="logo-m"
        pathLength={1}
        d="M150 360 V170 L256 290 L362 170 V360"
        fill="none"
        stroke="var(--primary-foreground)"
        strokeWidth="52"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        className="logo-corazon"
        d="M256 118 c-14-22-48-18-48 8 c0 22 30 36 48 52 c18-16 48-30 48-52 c0-26-34-30-48-8z"
        fill="#ffffff"
        fillOpacity="0.85"
      />
    </svg>
  );
}

/** Pantalla de carga: el ícono de la app animado. */
export function Cargando({ texto = "Cargando…" }: { texto?: string }) {
  return (
    <main className="grid min-h-dvh place-items-center" role="status" aria-live="polite">
      <div className="grid justify-items-center gap-3">
        <Logo animado className="size-24 drop-shadow-sm" />
        <span className="sr-only">{texto}</span>
      </div>
    </main>
  );
}
