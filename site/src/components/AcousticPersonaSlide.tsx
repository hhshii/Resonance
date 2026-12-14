import { useEffect, useRef, useState } from "react";
import { OpticalGrid } from "@/components/OpticalBackdrops";
import { GlassCard } from "@/components/GlassUI";
import { useMediaQuery } from "@/hooks/use-media-query";
import type { SiteStrings } from "@/lib/i18n";

const CENTER = 160;
const RADIUS = 98;

function axisPoint(axisIdx: number, value: number): [number, number] {
  const angle = -Math.PI / 2 + (axisIdx * Math.PI * 2) / 6;
  return [CENTER + Math.cos(angle) * RADIUS * value, CENTER + Math.sin(angle) * RADIUS * value];
}

function polygonPoints(values: readonly number[]): string {
  return values
    .map((val, idx) => {
      const [x, y] = axisPoint(idx, val);
      return `${x.toFixed(1)},${y.toFixed(1)}`;
    })
    .join(" ");
}

export function AcousticPersonaSlide({ t }: { t: SiteStrings }) {
  const copy = t.highlights;
  const [selectedIdx, setSelectedIdx] = useState(0);
  const active = copy.personas[selectedIdx];
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");
  const initialAxes = useRef(copy.personas[0].axes);
  const currentAxes = useRef<readonly number[]>(initialAxes.current);
  const polygonRef = useRef<SVGPolygonElement>(null);
  const dotsRef = useRef<SVGGElement>(null);

  useEffect(() => {
    const polygon = polygonRef.current;
    const dots = dotsRef.current?.querySelectorAll("circle");
    const from = currentAxes.current;
    const to = active.axes;
    if (!polygon || !dots || from === to) return;

    const draw = (values: readonly number[]) => {
      currentAxes.current = values;
      polygon.setAttribute("points", polygonPoints(values));
      dots.forEach((dot, index) => {
        const [x, y] = axisPoint(index, values[index]);
        dot.setAttribute("cx", x.toFixed(1));
        dot.setAttribute("cy", y.toFixed(1));
      });
    };

    if (reducedMotion) {
      draw(to);
      return;
    }

    const start = performance.now();
    let frame = 0;
    const tick = (now: number) => {
      const progress = Math.min(1, (now - start) / 280);
      if (progress === 1) {
        draw(to);
        return;
      }
      const eased = 1 - (1 - progress) ** 3;
      draw(from.map((value, index) => value + (to[index] - value) * eased));
      frame = requestAnimationFrame(tick);
    };
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [active, reducedMotion]);

  return (
    <article
      id="highlight-card-persona"
      aria-labelledby="persona-heading"
      className="instrument-panel relative isolate overflow-hidden rounded-[28px] bg-(--surface) text-(--fg) ring-1 ring-black/[0.07] dark:ring-white/[0.1]"
    >
      <div aria-hidden="true" className="pointer-events-none absolute inset-0 overflow-hidden select-none">
        <span
          className="absolute top-1/2 right-[8%] size-[460px] -translate-y-1/2 rounded-full"
          style={{ background: `radial-gradient(circle, ${active.glow} 0%, transparent 70%)` }}
        />
      </div>
      <OpticalGrid cols={19} rows={11} cellSize={44} tone="auto" />

      <div className="instrument-copy relative z-10 w-full min-w-0 max-w-md">
        <h3 id="persona-heading" className="text-[28px] leading-[1.12] font-semibold tracking-[-0.028em] sm:text-[38px]">
          {copy.personaTitle1}<br />{copy.personaTitle2}
        </h3>
        <p className="mt-3.5 text-[15px] leading-relaxed text-(--fg-muted) sm:text-[16px]">
          {copy.personaBody}
        </p>

        <div className="mt-6 grid grid-cols-2 gap-2.5" role="group" aria-labelledby="persona-heading">
          {copy.personas.map((persona, idx) => {
            const isSelected = idx === selectedIdx;
            return (
              <button
                key={persona.id}
                type="button"
                aria-pressed={isSelected}
                onClick={() => setSelectedIdx(idx)}
                className={`apple-press flex min-h-11 cursor-pointer items-center gap-2.5 rounded-2xl px-3.5 py-2.5 text-left text-[13px] font-medium transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0071E3] ${
                  isSelected
                    ? "bg-(--fg) text-(--bg) shadow-xs"
                    : "bg-(--surface-subtle) text-(--fg) ring-1 ring-black/[0.06] hover:bg-black/[0.05] dark:ring-white/[0.09] dark:hover:bg-white/[0.07]"
                }`}
              >
                <span
                  aria-hidden="true"
                  className="size-2 shrink-0 rounded-full"
                  style={{ backgroundColor: persona.color }}
                />
                <span className="truncate font-semibold">{persona.name}</span>
              </button>
            );
          })}
        </div>
      </div>

      <div className="relative z-10 flex w-full min-w-0 flex-col items-center justify-center gap-4">
        <svg
          viewBox="0 0 320 320"
          className="aspect-square w-full max-w-[250px] overflow-visible sm:max-w-[276px]"
          role="img"
          aria-label={`${active.name}: ${copy.personaAxes.map((label, i) => `${label} ${Math.round(active.axes[i] * 100)}%`).join(", ")}`}
        >
          {[0.34, 0.67, 1].map((ring) => (
            <polygon
              key={ring}
              points={polygonPoints([ring, ring, ring, ring, ring, ring])}
              fill="none"
              stroke="currentColor"
              strokeOpacity={ring === 1 ? 0.16 : 0.1}
              strokeWidth="1"
            />
          ))}
          {copy.personaAxes.map((label, idx) => {
            const [x, y] = axisPoint(idx, 1);
            const [lx, ly] = axisPoint(idx, 1.24);
            return (
              <g key={label}>
                <line x1={CENTER} y1={CENTER} x2={x} y2={y} stroke="currentColor" strokeOpacity="0.1" strokeWidth="1" />
                <text
                  x={lx}
                  y={ly + 4}
                  textAnchor="middle"
                  className="fill-(--fg-muted) text-[11px] font-medium"
                >
                  {label}
                </text>
              </g>
            );
          })}
          <polygon
            ref={polygonRef}
            points={polygonPoints(initialAxes.current)}
            fill={active.color}
            fillOpacity="0.22"
            stroke={active.color}
            strokeWidth="2.2"
            strokeLinejoin="round"
          />
          <g ref={dotsRef} fill={active.color}>
            {initialAxes.current.map((value, index) => {
              const [x, y] = axisPoint(index, value);
              return <circle key={index} cx={x} cy={y} r="3.5" />;
            })}
          </g>
        </svg>

        <GlassCard tint={0.78} blur={4} className="w-full max-w-[330px] rounded-[22px] p-4">
          <div className="flex items-center justify-between gap-2">
            <span className="flex items-center gap-2 text-[14px] font-semibold text-(--fg)">
              <span aria-hidden="true" className="size-2 rounded-full" style={{ backgroundColor: active.color }} />
              {active.name}
            </span>
            <span className="font-mono text-[11px] text-(--fg-muted) tabular-nums">{active.leq}</span>
          </div>
          <p className="mt-2 text-[12px] leading-relaxed text-(--fg-muted)">{active.summary}</p>
          <div className="mt-3 flex items-center justify-between border-t border-black/[0.08] pt-2.5 text-[11px] text-(--fg-muted) dark:border-white/[0.1]">
            <span>{copy.personaPeakLabel}</span>
            <span className="font-mono font-medium text-(--fg) tabular-nums">{active.window}</span>
          </div>
        </GlassCard>
      </div>
    </article>
  );
}
