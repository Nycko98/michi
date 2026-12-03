const R = 84;
const C = 2 * Math.PI * R;

export function Anillo({ total, meta }: { total: number; meta: number }) {
  const ok = total >= meta;
  const color = ok ? "var(--ok)" : "var(--primary)";
  return (
    <div className="relative grid min-h-60 place-items-center md:min-h-72">
      <svg viewBox="0 0 200 200" className="h-auto w-[min(100%,250px)] md:w-[min(100%,310px)]" aria-hidden>
        <circle cx="100" cy="100" r={R} fill="none" stroke="var(--border)" strokeWidth="16" />
        <circle
          cx="100"
          cy="100"
          r={R}
          fill="none"
          stroke={color}
          strokeWidth="16"
          strokeLinecap="round"
          transform="rotate(-90 100 100)"
          strokeDasharray={C}
          strokeDashoffset={C * (1 - Math.min(total / meta, 1))}
          className="transition-[stroke-dashoffset] duration-500 motion-reduce:transition-none"
        />
      </svg>
      <div className="absolute inset-0 grid place-content-center text-center">
        <div className="text-5xl font-black leading-none whitespace-nowrap tabular-nums md:text-6xl">
          {total}
          <small className="text-[0.4em] font-extrabold text-muted-foreground"> ml</small>
        </div>
        <div className="mt-1.5 font-extrabold whitespace-nowrap" style={{ color }}>
          {ok ? (total > meta ? `Meta cumplida (+${total - meta} ml)` : "Meta cumplida") : `Faltan ${meta - total} ml`}
        </div>
        <div className="text-sm text-muted-foreground">Meta: {meta} ml</div>
      </div>
    </div>
  );
}
