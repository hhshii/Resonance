import { useId, useMemo, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";
import { RotateCw } from "lucide-react";
import { OpticalGrid } from "@/components/OpticalBackdrops";
import { GlassCard } from "@/components/GlassUI";
import { useMediaQuery } from "@/hooks/use-media-query";
import type { LocaleCode, MilestoneShowcaseItem, SiteStrings } from "@/lib/i18n";

interface MetalPalette {
  body: string;
  rim: string;
  edgeDark: string;
  enamelTop: string;
  enamelMid: string;
  enamelBottom: string;
  motifBright: string;
  motifMid: string;
  motifAccent: string;
  motifDeep: string;
  textTop: string;
  textBottom: string;
  glow: string;
  dot: string;
}

const METALS: Record<MilestoneShowcaseItem["metal"], MetalPalette> = {
  sapphire: {
    body: "#5294F0",
    rim: "#CCE8FF",
    edgeDark: "#1B3A70",
    enamelTop: "#142952",
    enamelMid: "#2E6BD6",
    enamelBottom: "#081229",
    motifBright: "#8FD1FF",
    motifMid: "#2E6EDB",
    motifAccent: "#3DBDFA",
    motifDeep: "#1F407A",
    textTop: "#FFFFFF",
    textBottom: "#8FD1FF",
    glow: "rgba(59,130,246,0.34)",
    dot: "#60A5FA",
  },
  gold: {
    body: "#EBB847",
    rim: "#FFF0B8",
    edgeDark: "#70490C",
    enamelTop: "#4A2B0A",
    enamelMid: "#945C14",
    enamelBottom: "#1C0F03",
    motifBright: "#FFE894",
    motifMid: "#DB8C1C",
    motifAccent: "#FCC22E",
    motifDeep: "#73450D",
    textTop: "#FFFAE6",
    textBottom: "#F2C75C",
    glow: "rgba(245,158,11,0.32)",
    dot: "#FBBF24",
  },
  emerald: {
    body: "#38C294",
    rim: "#BDFAE0",
    edgeDark: "#0F523D",
    enamelTop: "#0A3B2B",
    enamelMid: "#149970",
    enamelBottom: "#051C14",
    motifBright: "#8AF7C9",
    motifMid: "#179E73",
    motifAccent: "#33D69E",
    motifDeep: "#125740",
    textTop: "#F2FFF9",
    textBottom: "#73EDC2",
    glow: "rgba(16,185,129,0.32)",
    dot: "#34D399",
  },
  amethyst: {
    body: "#9E7AF2",
    rim: "#E0CFFF",
    edgeDark: "#3F2178",
    enamelTop: "#2B1752",
    enamelMid: "#804DE0",
    enamelBottom: "#120826",
    motifBright: "#DEC7FF",
    motifMid: "#854DE6",
    motifAccent: "#BF85FC",
    motifDeep: "#42247D",
    textTop: "#FAF5FF",
    textBottom: "#C9ADFF",
    glow: "rgba(139,92,246,0.34)",
    dot: "#A78BFA",
  },
};

function roundedPolygonPath(cx: number, cy: number, radius: number, sides: number, cornerRadius: number, rotation: number): string {
  const pts = Array.from({ length: sides }, (_, i) => {
    const a = rotation + (i * Math.PI * 2) / sides;
    return { x: cx + Math.cos(a) * radius, y: cy + Math.sin(a) * radius };
  });
  let d = "";
  for (let i = 0; i < sides; i++) {
    const prev = pts[(i - 1 + sides) % sides];
    const curr = pts[i];
    const next = pts[(i + 1) % sides];
    const dx1 = prev.x - curr.x;
    const dy1 = prev.y - curr.y;
    const dx2 = next.x - curr.x;
    const dy2 = next.y - curr.y;
    const l1 = Math.hypot(dx1, dy1);
    const l2 = Math.hypot(dx2, dy2);
    const cr = Math.min(cornerRadius, l1 * 0.38, l2 * 0.38);
    const p1x = curr.x + (dx1 / l1) * cr;
    const p1y = curr.y + (dy1 / l1) * cr;
    const p2x = curr.x + (dx2 / l2) * cr;
    const p2y = curr.y + (dy2 / l2) * cr;
    d += i === 0 ? `M${p1x.toFixed(2)} ${p1y.toFixed(2)}` : `L${p1x.toFixed(2)} ${p1y.toFixed(2)}`;
    d += `Q${curr.x.toFixed(2)} ${curr.y.toFixed(2)} ${p2x.toFixed(2)} ${p2y.toFixed(2)}`;
  }
  return `${d}Z`;
}

function shapePath(shape: MilestoneShowcaseItem["shape"], r: number): string {
  const cx = 100;
  const cy = 100;
  switch (shape) {
    case "hexagon":
      return roundedPolygonPath(cx, cy, r, 6, r * 0.24, -Math.PI / 2);
    case "octagon":
      return roundedPolygonPath(cx, cy, r, 8, r * 0.18, Math.PI / 8);
    case "shield": {
      const top = cy - r * 0.96;
      const shoulderY = cy - r * 0.22;
      return [
        `M${cx} ${top.toFixed(2)}`,
        `C${(cx + r * 0.56).toFixed(2)} ${(cy - r * 0.94).toFixed(2)} ${(cx + r * 0.92).toFixed(2)} ${(cy - r * 0.68).toFixed(2)} ${(cx + r * 0.9).toFixed(2)} ${shoulderY.toFixed(2)}`,
        `C${(cx + r * 0.88).toFixed(2)} ${(cy + r * 0.38).toFixed(2)} ${(cx + r * 0.44).toFixed(2)} ${(cy + r * 0.8).toFixed(2)} ${cx} ${(cy + r).toFixed(2)}`,
        `C${(cx - r * 0.44).toFixed(2)} ${(cy + r * 0.8).toFixed(2)} ${(cx - r * 0.88).toFixed(2)} ${(cy + r * 0.38).toFixed(2)} ${(cx - r * 0.9).toFixed(2)} ${shoulderY.toFixed(2)}`,
        `C${(cx - r * 0.92).toFixed(2)} ${(cy - r * 0.68).toFixed(2)} ${(cx - r * 0.56).toFixed(2)} ${(cy - r * 0.94).toFixed(2)} ${cx} ${top.toFixed(2)}Z`,
      ].join(" ");
    }
    case "scallop": {
      const steps = 96;
      const parts: string[] = [];
      for (let i = 0; i <= steps; i++) {
        const a = (i / steps) * Math.PI * 2 - Math.PI / 2;
        const rad = r * (0.92 + 0.08 * Math.cos(a * 12));
        const x = cx + Math.cos(a) * rad;
        const y = cy + Math.sin(a) * rad;
        parts.push(`${i === 0 ? "M" : "L"}${x.toFixed(2)} ${y.toFixed(2)}`);
      }
      return `${parts.join("")}Z`;
    }
  }
}

const EDGE_LAYERS = [-4, -2, 0, 2, 4] as const;

function MedalEmblem({ id, gradId, palette }: { id: MilestoneShowcaseItem["id"]; gradId: string; palette: MetalPalette }) {
  switch (id) {
    case "hours500":
      return (
        <g transform="translate(0 -12)">
          {[-26, -13, 0, 13, 26].map((dx, i) => {
            const heights = [18, 30, 44, 30, 18];
            const h = heights[i];
            return (
              <rect
                key={dx}
                x={100 + dx - 3.6}
                y={82 - h / 2}
                width={7.2}
                height={h}
                rx={3.6}
                fill={`url(#${gradId})`}
                stroke="rgba(255,255,255,0.45)"
                strokeWidth="0.8"
              />
            );
          })}
        </g>
      );
    case "streak30":
      return (
        <g transform="translate(0 -10)">
          <path
            d="M100 44 C109 56 123 66 123 82 C123 96 112 106 100 106 C88 106 77 96 77 82 C77 72 82 64 87 58 C87 65 90 69 94 70 C92 60 95 51 100 44 Z"
            fill={`url(#${gradId})`}
            stroke="rgba(255,255,255,0.48)"
            strokeWidth="0.9"
          />
          <path
            d="M100 68 C105 74 110 80 110 88 C110 95 105 100 100 100 C95 100 90 95 90 88 C90 82 94 76 100 68 Z"
            fill={palette.textTop}
            fillOpacity="0.82"
          />
        </g>
      );
    case "gentleWeek":
      return (
        <g transform="translate(0 -10)">
          <path
            d="M100 48 L124 58 V76 C124 91 113 102 100 107 C87 102 76 91 76 76 V58 Z"
            fill={`url(#${gradId})`}
            stroke="rgba(255,255,255,0.46)"
            strokeWidth="0.9"
          />
          <path
            d="M90 77 L97.5 84.5 L112 68.5"
            fill="none"
            stroke={palette.enamelBottom}
            strokeWidth="4.4"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
          <path
            d="M90 77 L97.5 84.5 L112 68.5"
            fill="none"
            stroke={palette.textTop}
            strokeWidth="2.4"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </g>
      );
    case "nightOwl":
      return (
        <g transform="translate(0 -10)">
          <path
            d="M111 52 A27 27 0 1 0 124 91 A21 21 0 1 1 111 52 Z"
            fill={`url(#${gradId})`}
            stroke="rgba(255,255,255,0.45)"
            strokeWidth="0.9"
          />
          <path d="M119 57 L121 62 L126 64 L121 66 L119 71 L117 66 L112 64 L117 62 Z" fill={palette.textTop} />
          <circle cx="111" cy="75" r="2.2" fill={palette.motifBright} />
        </g>
      );
  }
}

export function MilestonesSlide({ t, locale }: { t: SiteStrings; locale: LocaleCode }) {
  const uid = useId().replace(/:/g, "");
  const copy = t.highlights;
  const [selectedIdx, setSelectedIdx] = useState(0);
  const [rotY, setRotY] = useState(0);
  const [tilt, setTilt] = useState({ x: 0, y: 0 });
  const [dragging, setDragging] = useState(false);
  const dragRef = useRef<{ id: number; startX: number; startY: number; startRotY: number; moved: boolean } | null>(null);
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");

  const active = copy.milestones[selectedIdx];
  const palette = METALS[active.metal];
  const isBackVisible = Math.abs(((rotY % 360) + 360) % 360 - 180) < 90;

  const formattedDate = useMemo(() => {
    const [year, month, day] = active.achievedDate.split("-").map(Number);
    return new Intl.DateTimeFormat(locale, { year: "numeric", month: "short", day: "numeric", timeZone: "UTC" }).format(
      new Date(Date.UTC(year, month - 1, day)),
    );
  }, [active.achievedDate, locale]);

  const outerPath = useMemo(() => shapePath(active.shape, 92), [active.shape]);
  const innerRimPath = useMemo(() => shapePath(active.shape, 82), [active.shape]);
  const enamelPath = useMemo(() => shapePath(active.shape, 76), [active.shape]);
  const backRingPath = useMemo(() => shapePath(active.shape, 68), [active.shape]);

  function selectMedal(idx: number) {
    if (idx === selectedIdx) return;
    setSelectedIdx(idx);
    setRotY((prev) => Math.round(prev / 360) * 360);
    setTilt({ x: 0, y: 0 });
  }

  function toggleFlip() {
    setRotY((prev) => {
      const snapped = Math.round(prev / 180) * 180;
      const showingBack = Math.abs(((snapped % 360) + 360) % 360 - 180) < 90;
      return showingBack ? snapped - 180 : snapped + 180;
    });
  }

  function onPointerDown(event: PointerEvent<HTMLDivElement>) {
    if (!event.isPrimary || event.button !== 0) return;
    dragRef.current = {
      id: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      startRotY: rotY,
      moved: false,
    };
    setDragging(true);
    event.currentTarget.setPointerCapture(event.pointerId);
  }

  function onPointerMove(event: PointerEvent<HTMLDivElement>) {
    const drag = dragRef.current;
    if (drag && drag.id === event.pointerId) {
      const dx = event.clientX - drag.startX;
      const dy = event.clientY - drag.startY;
      if (Math.hypot(dx, dy) > 6) drag.moved = true;
      if (!reducedMotion) {
        setRotY(drag.startRotY + dx * 0.85);
        setTilt({ x: Math.max(-14, Math.min(14, -dy * 0.14)), y: 0 });
      }
      return;
    }

    if (reducedMotion || event.pointerType !== "mouse") return;
    const rect = event.currentTarget.getBoundingClientRect();
    const nx = ((event.clientX - rect.left) / rect.width - 0.5) * 2;
    const ny = ((event.clientY - rect.top) / rect.height - 0.5) * 2;
    setTilt({ x: -ny * 9, y: nx * 11 });
  }

  function onPointerUp(event: PointerEvent<HTMLDivElement>) {
    const drag = dragRef.current;
    if (!drag || drag.id !== event.pointerId) return;
    dragRef.current = null;
    setDragging(false);
    setTilt({ x: 0, y: 0 });
    if (!drag.moved) {
      toggleFlip();
    } else {
      setRotY((prev) => Math.round(prev / 180) * 180);
    }
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault();
      toggleFlip();
    } else if (event.key === "ArrowRight") {
      event.preventDefault();
      setRotY((prev) => Math.round(prev / 180) * 180 + 180);
    } else if (event.key === "ArrowLeft") {
      event.preventDefault();
      setRotY((prev) => Math.round(prev / 180) * 180 - 180);
    }
  }

  const totalRotY = rotY + (dragging ? 0 : tilt.y);
  const totalRotX = reducedMotion ? 0 : tilt.x;
  const sheenOffset = Math.max(-35, Math.min(35, ((totalRotY % 180) / 180) * 44));

  return (
    <article
      id="highlight-card-milestones"
      aria-labelledby="milestones-heading"
      className="instrument-panel relative isolate overflow-hidden rounded-[28px] bg-[#07090F] text-white ring-1 ring-white/[0.09]"
    >
      <div aria-hidden="true" className="pointer-events-none absolute inset-0 overflow-hidden select-none">
        <span
          className="absolute top-1/2 right-[6%] size-[460px] -translate-y-1/2 rounded-full transition-[background] duration-500"
          style={{ background: `radial-gradient(circle, ${palette.glow} 0%, transparent 70%)` }}
        />
      </div>
      <OpticalGrid cols={19} rows={11} cellSize={44} tone="dark" className="opacity-65" />

      <div className="instrument-copy relative z-10 w-full min-w-0 max-w-md">
        <h3 id="milestones-heading" className="text-[28px] leading-[1.12] font-semibold tracking-[-0.028em] sm:text-[38px]">
          {copy.milestonesTitle1}<br />{copy.milestonesTitle2}
        </h3>
        <p className="mt-3.5 text-[15px] leading-relaxed text-[#A1A1AA] sm:text-[16px]">
          {copy.milestonesBody}
        </p>

        <div className="mt-6 grid grid-cols-2 gap-2.5" role="group" aria-labelledby="milestones-heading">
          {copy.milestones.map((item, idx) => {
            const isSelected = idx === selectedIdx;
            const itemPalette = METALS[item.metal];
            return (
              <button
                key={item.id}
                type="button"
                aria-pressed={isSelected}
                onClick={() => selectMedal(idx)}
                className={`apple-press flex min-h-12 min-w-0 cursor-pointer items-center gap-2.5 rounded-2xl px-3.5 py-2.5 text-left text-[13px] font-medium transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#3291FF] ${
                  isSelected
                    ? "bg-white text-[#0B0C0E] shadow-xs"
                    : "bg-white/[0.06] text-white ring-1 ring-white/[0.1] hover:bg-white/[0.11]"
                }`}
              >
                <span
                  aria-hidden="true"
                  className="size-2.5 shrink-0 rounded-full ring-1 ring-white/25"
                  style={{ backgroundColor: itemPalette.dot }}
                />
                <span className="min-w-0 flex-1">
                  <span className="block truncate font-semibold">{item.title}</span>
                  <span className={`font-mono mt-0.5 block text-[10px] ${isSelected ? "text-[#5A5E68]" : "text-white/55"}`}>
                    {item.num} {item.unit}
                  </span>
                </span>
              </button>
            );
          })}
        </div>
      </div>

      <div className="relative z-10 flex w-full min-w-0 flex-col items-center justify-center gap-5">
        <div
          role="button"
          tabIndex={0}
          aria-pressed={isBackVisible}
          aria-label={`${active.title} — ${copy.milestonesFlipHint}`}
          onPointerDown={onPointerDown}
          onPointerMove={onPointerMove}
          onPointerUp={onPointerUp}
          onPointerCancel={onPointerUp}
          onPointerLeave={() => { if (!dragging) setTilt({ x: 0, y: 0 }); }}
          onKeyDown={onKeyDown}
          className="group relative flex size-[224px] cursor-grab touch-none items-center justify-center rounded-full outline-none select-none active:cursor-grabbing focus-visible:ring-2 focus-visible:ring-[#3291FF] focus-visible:ring-offset-4 focus-visible:ring-offset-[#07090F] sm:size-[248px]"
          style={{ perspective: "920px" }}
        >
          <div
            className={`relative size-full will-change-transform ${
              dragging || reducedMotion ? "" : "transition-transform duration-[540ms] ease-[cubic-bezier(0.22,1,0.36,1)]"
            }`}
            style={{
              transformStyle: "preserve-3d",
              transform: `rotateX(${totalRotX.toFixed(2)}deg) rotateY(${totalRotY.toFixed(2)}deg)`,
            }}
          >
            {/* Metallic 3D coin thickness layers */}
            {EDGE_LAYERS.map((z) => (
              <svg
                key={z}
                aria-hidden="true"
                viewBox="0 0 200 200"
                className="pointer-events-none absolute inset-0 size-full"
                style={{ transform: `translateZ(${z}px)` }}
              >
                <path d={outerPath} fill={z === 0 ? palette.body : palette.edgeDark} />
              </svg>
            ))}

            {/* Front Face */}
            <svg
              aria-hidden="true"
              viewBox="0 0 200 200"
              className="pointer-events-none absolute inset-0 size-full drop-shadow-[0_18px_32px_rgba(0,0,0,0.55)]"
              style={{ transform: "translateZ(6px)", backfaceVisibility: "hidden" }}
            >
              <defs>
                <linearGradient id={`${uid}-rim`} x1="12%" y1="8%" x2="88%" y2="92%">
                  <stop offset="0%" stopColor={palette.rim} />
                  <stop offset="42%" stopColor={palette.body} />
                  <stop offset="76%" stopColor={palette.edgeDark} />
                  <stop offset="100%" stopColor={palette.rim} />
                </linearGradient>
                <radialGradient id={`${uid}-enamel`} cx="35%" cy="26%" r="78%">
                  <stop offset="0%" stopColor={palette.enamelMid} />
                  <stop offset="52%" stopColor={palette.enamelTop} />
                  <stop offset="100%" stopColor={palette.enamelBottom} />
                </radialGradient>
                <linearGradient id={`${uid}-motif`} x1="20%" y1="10%" x2="80%" y2="90%">
                  <stop offset="0%" stopColor="#FFFFFF" />
                  <stop offset="38%" stopColor={palette.motifBright} />
                  <stop offset="76%" stopColor={palette.motifAccent} />
                  <stop offset="100%" stopColor={palette.motifDeep} />
                </linearGradient>
                <linearGradient id={`${uid}-sheen`} x1={`${15 + sheenOffset}%`} y1="0%" x2={`${75 + sheenOffset}%`} y2="100%">
                  <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0" />
                  <stop offset="46%" stopColor="#FFFFFF" stopOpacity="0.18" />
                  <stop offset="52%" stopColor="#FFFFFF" stopOpacity="0.04" />
                  <stop offset="100%" stopColor="#FFFFFF" stopOpacity="0" />
                </linearGradient>
                <clipPath id={`${uid}-clip-front`}>
                  <path d={outerPath} />
                </clipPath>
              </defs>

              <path d={outerPath} fill={`url(#${uid}-rim)`} />
              <path d={innerRimPath} fill={palette.edgeDark} fillOpacity="0.55" />
              <path d={enamelPath} fill={`url(#${uid}-enamel)`} stroke={palette.rim} strokeOpacity="0.38" strokeWidth="1.2" />

              <MedalEmblem id={active.id} gradId={`${uid}-motif`} palette={palette} />

              <text
                x="100"
                y="133"
                textAnchor="middle"
                fill={palette.textTop}
                className="font-num text-[27px] font-bold tracking-[-0.03em]"
              >
                {active.num}
              </text>
              <text
                x="100"
                y="150"
                textAnchor="middle"
                fill={palette.textBottom}
                className="font-mono text-[10px] font-semibold tracking-[0.18em]"
              >
                {active.unit}
              </text>

              <g clipPath={`url(#${uid}-clip-front)`}>
                <rect x="0" y="0" width="200" height="200" fill={`url(#${uid}-sheen)`} />
              </g>
            </svg>

            {/* Back Face (Engraving) */}
            <svg
              aria-hidden="true"
              viewBox="0 0 200 200"
              className="pointer-events-none absolute inset-0 size-full drop-shadow-[0_18px_32px_rgba(0,0,0,0.55)]"
              style={{ transform: "rotateY(180deg) translateZ(6px)", backfaceVisibility: "hidden" }}
            >
              <defs>
                <linearGradient id={`${uid}-back-plate`} x1="15%" y1="10%" x2="85%" y2="90%">
                  <stop offset="0%" stopColor={palette.enamelTop} />
                  <stop offset="50%" stopColor={palette.enamelBottom} />
                  <stop offset="100%" stopColor={palette.edgeDark} />
                </linearGradient>
              </defs>

              <path d={outerPath} fill={`url(#${uid}-rim)`} />
              <path d={enamelPath} fill={`url(#${uid}-back-plate)`} />
              <path
                d={backRingPath}
                fill="none"
                stroke={palette.rim}
                strokeOpacity="0.28"
                strokeWidth="1"
                strokeDasharray="2 3"
              />

              <text
                x="100"
                y="68"
                textAnchor="middle"
                fill={palette.textBottom}
                fillOpacity="0.72"
                className="font-mono text-[8.5px] font-semibold tracking-[0.24em]"
              >
                RESONANCE
              </text>
              <line x1="74" y1="78" x2="126" y2="78" stroke={palette.rim} strokeOpacity="0.25" strokeWidth="1" />

              <text
                x="100"
                y="102"
                textAnchor="middle"
                fill={palette.textTop}
                className="font-mono text-[13px] font-semibold tracking-[0.06em]"
              >
                {active.engraving}
              </text>
              <text
                x="100"
                y="124"
                textAnchor="middle"
                fill={palette.textBottom}
                className="font-num text-[11px] font-medium"
              >
                {formattedDate}
              </text>

              <path d="M100 138 L104 142 L100 146 L96 142 Z" fill={palette.rim} fillOpacity="0.6" />
            </svg>
          </div>
        </div>

        <GlassCard tone="dark" tint={0.56} blur={4} className="w-full max-w-[332px] rounded-[22px] p-4">
          <div className="flex items-center justify-between gap-2">
            <span className="flex min-w-0 items-center gap-2 text-[14px] font-semibold text-white">
              <span aria-hidden="true" className="size-2 shrink-0 rounded-full" style={{ backgroundColor: palette.dot }} />
              <span className="truncate">{active.title}</span>
            </span>
            <span className="shrink-0 rounded-full bg-white/[0.08] px-2 py-0.5 text-[11px] font-medium text-white/80">
              {active.category}
            </span>
          </div>
          <p className="mt-2 text-[12px] leading-relaxed text-[#B6B9C4]">{active.desc}</p>
          <div className="mt-3 flex items-center justify-between gap-2 border-t border-white/[0.1] pt-2.5 text-[11px]">
            <span className="font-num text-white/65">
              {copy.milestonesBackLabel} · <span className="font-medium text-white">{formattedDate}</span>
            </span>
            <button
              type="button"
              onClick={toggleFlip}
              className="apple-press inline-flex cursor-pointer items-center gap-1 rounded-full bg-white/[0.08] px-2.5 py-1 text-[11px] font-medium text-white/90 hover:bg-white/[0.14] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#3291FF]"
            >
              <RotateCw aria-hidden="true" className="size-3" />
              <span>{copy.milestonesFlipHint}</span>
            </button>
          </div>
        </GlassCard>
      </div>
    </article>
  );
}
