/** Logo de Michi: M con corazón (mismo dibujo que el ícono de la app). */
export function Logo({ className = "mx-auto size-20" }: { className?: string }) {
  return (
    <svg viewBox="0 0 512 512" className={className} role="img" aria-label="Michi">
      <rect width="512" height="512" rx="112" fill="var(--primary)" />
      <path
        d="M150 360 V170 L256 290 L362 170 V360"
        fill="none"
        stroke="var(--primary-foreground)"
        strokeWidth="52"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path d="M256 118 c-14-22-48-18-48 8 c0 22 30 36 48 52 c18-16 48-30 48-52 c0-26-34-30-48-8z" fill="#ffffff" fillOpacity="0.85" />
    </svg>
  );
}
