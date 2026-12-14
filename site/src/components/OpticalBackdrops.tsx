import { useId } from "react";

export function OpticalGrid({
  cols = 15,
  rows = 9,
  cellSize = 44,
  tone = "auto",
  className = "",
}: {
  cols?: number;
  rows?: number;
  cellSize?: number;
  tone?: "auto" | "light" | "dark";
  className?: string;
}) {
  const gradId = useId();
  const width = cols * cellSize;
  const height = rows * cellSize;
  const colorClass =
    tone === "dark" ? "text-white/[0.14]" : tone === "light" ? "text-black/[0.065]" : "text-black/[0.065] dark:text-white/[0.12]";

  const segments: string[] = [];
  for (let c = 1; c < cols; c++) segments.push(`M${c * cellSize} 0V${height}`);
  for (let r = 1; r < rows; r++) segments.push(`M0 ${r * cellSize}H${width}`);

  return (
    <div aria-hidden="true" className="pointer-events-none absolute inset-0 -z-10 overflow-hidden rounded-[inherit] select-none">
      <svg
        width={width}
        height={height}
        viewBox={`0 0 ${width} ${height}`}
        fill="none"
        className={`absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 ${colorClass} ${className}`}
      >
        <defs>
          <radialGradient id={gradId} cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="currentColor" stopOpacity="1" />
            <stop offset="62%" stopColor="currentColor" stopOpacity="0.65" />
            <stop offset="100%" stopColor="currentColor" stopOpacity="0" />
          </radialGradient>
        </defs>
        <path d={segments.join(" ")} stroke={`url(#${gradId})`} strokeWidth="1" />
      </svg>
    </div>
  );
}

type AtmosphereVariant = "hero" | "dark-privacy" | "dark-footprint" | "light-studio" | "light-gear";

const ATMOSPHERES: Record<AtmosphereVariant, readonly { cls: string; bg: string }[]> = {
  hero: [
    { cls: "-top-24 left-1/2 h-[540px] w-[960px] -translate-x-1/2", bg: "radial-gradient(ellipse at center, rgba(0,113,227,0.12) 0%, rgba(56,189,248,0.06) 42%, rgba(255,255,255,0) 72%)" },
    { cls: "top-[42%] left-[8%] size-[360px]", bg: "radial-gradient(circle, rgba(99,102,241,0.08) 0%, rgba(99,102,241,0.02) 48%, transparent 72%)" },
    { cls: "top-[36%] right-[6%] size-[380px]", bg: "radial-gradient(circle, rgba(14,165,233,0.1) 0%, rgba(56,189,248,0.025) 48%, transparent 72%)" },
  ],
  "dark-privacy": [
    { cls: "top-[8%] left-[12%] size-[420px] opacity-70 dark:opacity-100", bg: "radial-gradient(circle, rgba(45,212,191,0.22) 0%, rgba(14,165,233,0.08) 46%, transparent 72%)" },
    { cls: "right-[8%] bottom-[10%] size-[460px] opacity-60 dark:opacity-100", bg: "radial-gradient(circle, rgba(37,99,235,0.28) 0%, rgba(59,130,246,0.09) 48%, transparent 72%)" },
    { cls: "top-[46%] left-1/2 h-[320px] w-[680px] -translate-x-1/2 -translate-y-1/2 opacity-65 dark:opacity-100", bg: "radial-gradient(ellipse at center, rgba(56,189,248,0.16) 0%, rgba(99,102,241,0.06) 52%, transparent 74%)" },
  ],
  "dark-footprint": [
    { cls: "-top-24 right-[8%] size-[360px]", bg: "radial-gradient(circle, rgba(56,189,248,0.34) 0%, rgba(37,99,235,0.14) 48%, transparent 72%)" },
    { cls: "-bottom-24 right-[28%] size-[340px]", bg: "radial-gradient(circle, rgba(45,212,191,0.26) 0%, rgba(14,165,233,0.08) 48%, transparent 72%)" },
  ],
  "light-gear": [
    { cls: "top-[12%] right-[10%] size-[340px]", bg: "radial-gradient(circle, rgba(0,113,227,0.15) 0%, rgba(56,189,248,0.06) 48%, transparent 74%)" },
    { cls: "bottom-[-60px] left-[28%] size-[320px]", bg: "radial-gradient(circle, rgba(99,102,241,0.12) 0%, rgba(99,102,241,0.03) 48%, transparent 74%)" },
  ],
  "light-studio": [
    { cls: "top-[10%] left-[12%] size-[340px]", bg: "radial-gradient(circle, rgba(0,113,227,0.11) 0%, rgba(56,189,248,0.04) 48%, transparent 72%)" },
    { cls: "right-[10%] bottom-[6%] size-[360px]", bg: "radial-gradient(circle, rgba(16,185,129,0.09) 0%, rgba(14,165,233,0.035) 48%, transparent 72%)" },
  ],
};

export function AcousticAtmosphere({ variant, className = "" }: { variant: AtmosphereVariant; className?: string }) {
  return (
    <div aria-hidden="true" className={`pointer-events-none absolute inset-0 overflow-hidden select-none ${className}`}>
      {ATMOSPHERES[variant].map((orb, i) => (
        <span key={i} className={`absolute rounded-full ${orb.cls}`} style={{ background: orb.bg }} />
      ))}
    </div>
  );
}

const RIVET_POS = {
  "bottom-left": "-bottom-[3.5px] -left-[3.5px]",
  "bottom-right": "-bottom-[3.5px] -right-[3.5px]",
  "top-left": "-top-[3.5px] -left-[3.5px]",
  "top-right": "-top-[3.5px] -right-[3.5px]",
} as const;

export function RailRivet({
  position,
  tone = "auto",
}: {
  position: keyof typeof RIVET_POS;
  tone?: "auto" | "light" | "dark";
}) {
  const colorClass =
    tone === "dark"
      ? "border-white/25 bg-[#07090D]"
      : tone === "light"
        ? "border-black/20 bg-[#FBFBFD]"
        : "border-black/20 bg-(--bg) dark:border-white/25";

  return (
    <i
      aria-hidden="true"
      className={`pointer-events-none absolute z-10 hidden size-[6px] rounded-full border sm:block ${RIVET_POS[position]} ${colorClass}`}
    />
  );
}
