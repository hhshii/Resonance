import { useEffect, useRef, useState } from "react";
import type { SiteStrings } from "@/lib/i18n";
import { GEAR_PROFILES } from "@/lib/showcase-data";

export function usePrefersReducedMotion(): boolean {
  const [reduced, setReduced] = useState(false);
  useEffect(() => {
    const mq = window.matchMedia("(prefers-reduced-motion: reduce)");
    setReduced(mq.matches);
    const onChange = (e: MediaQueryListEvent) => setReduced(e.matches);
    mq.addEventListener("change", onChange);
    return () => mq.removeEventListener("change", onChange);
  }, []);
  return reduced;
}

/**
 * Hairline 2px Apple Blue scroll progress indicator tucked beneath the sticky Local Nav.
 */
export function ScrollProgressBar() {
  const barRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    let raf = 0;
    const update = () => {
      raf = 0;
      const doc = document.documentElement;
      const maxScroll = Math.max(1, doc.scrollHeight - window.innerHeight);
      const progress = Math.min(1, Math.max(0, window.scrollY / maxScroll));
      if (barRef.current) {
        barRef.current.style.transform = `scaleX(${progress})`;
        barRef.current.style.opacity = window.scrollY > 24 ? "1" : "0";
      }
    };
    const onScroll = () => {
      if (!raf) raf = requestAnimationFrame(update);
    };
    update();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", onScroll, { passive: true });
    return () => {
      if (raf) cancelAnimationFrame(raf);
      window.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", onScroll);
    };
  }, []);

  return (
    <div
      aria-hidden="true"
      className="pointer-events-none absolute inset-x-0 bottom-0 h-[2px] overflow-hidden"
    >
      <div
        ref={barRef}
        className="h-full w-full origin-left bg-[#0071E3] transition-opacity duration-200 will-change-transform"
        style={{ transform: "scaleX(0)", opacity: 0 }}
      />
    </div>
  );
}

/**
 * Exponential ease-out Apple scroll reveal (one-shot, GPU transform + opacity).
 */
export function Reveal({
  children,
  className = "",
  delayMs = 0,
}: {
  children: React.ReactNode;
  className?: string;
  delayMs?: number;
}) {
  const ref = useRef<HTMLDivElement | null>(null);
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    const node = ref.current;
    if (!node) return;
    const io = new IntersectionObserver(
      (entries) => {
        if (entries[0]?.isIntersecting) {
          setVisible(true);
          io.disconnect();
        }
      },
      { threshold: 0.14, rootMargin: "0px 0px -36px 0px" },
    );
    io.observe(node);
    return () => io.disconnect();
  }, []);

  return (
    <div
      ref={ref}
      data-visible={visible ? "true" : "false"}
      style={{ transitionDelay: `${delayMs}ms` }}
      className={`apple-reveal ${className}`}
    >
      {children}
    </div>
  );
}

/**
 * Apple Keynote-style tabular number count-up on first viewport entry.
 */
export function AnimatedNumber({
  target,
  suffix = "",
  durationMs = 900,
}: {
  target: number;
  suffix?: string;
  durationMs?: number;
}) {
  const reducedMotion = usePrefersReducedMotion();
  const ref = useRef<HTMLSpanElement | null>(null);
  const [val, setVal] = useState<number>(target);
  const startedRef = useRef(false);

  useEffect(() => {
    if (reducedMotion) {
      setVal(target);
      return;
    }
    const node = ref.current;
    if (!node) return;

    const io = new IntersectionObserver(
      (entries) => {
        if (!entries[0]?.isIntersecting || startedRef.current) return;
        startedRef.current = true;
        io.disconnect();

        const startTime = performance.now();
        const tick = (now: number) => {
          const elapsed = now - startTime;
          const progress = Math.min(1, elapsed / durationMs);
          // easeOutExpo
          const eased = progress === 1 ? 1 : 1 - Math.pow(2, -10 * progress);
          setVal(Math.round(target * eased));
          if (progress < 1) requestAnimationFrame(tick);
        };
        setVal(0);
        requestAnimationFrame(tick);
      },
      { threshold: 0.35 },
    );
    io.observe(node);
    return () => io.disconnect();
  }, [target, durationMs, reducedMotion]);

  return (
    <span ref={ref} className="font-num">
      {val}
      {suffix}
    </span>
  );
}

/**
 * Pointer-tracked specular glass sheen card (Apple dark surface polish).
 */
export function SpecularCard({
  children,
  className = "",
}: {
  children: React.ReactNode;
  className?: string;
}) {
  const ref = useRef<HTMLDivElement | null>(null);

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (e.pointerType !== "mouse" || !ref.current) return;
    const rect = ref.current.getBoundingClientRect();
    const x = ((e.clientX - rect.left) / rect.width) * 100;
    const y = ((e.clientY - rect.top) / rect.height) * 100;
    ref.current.style.setProperty("--spot-x", `${x}%`);
    ref.current.style.setProperty("--spot-y", `${y}%`);
  };

  return (
    <div ref={ref} onPointerMove={handlePointerMove} className={`apple-specular ${className}`}>
      {children}
    </div>
  );
}

const RANGE_WAVE_PROFILES: number[][] = [
  [18, 32, 24, 54, 86, 68, 46, 94, 72, 58, 42, 64, 78, 52, 34, 22],
  [24, 40, 56, 38, 72, 92, 60, 48, 80, 66, 52, 74, 44, 30, 26, 18],
  [14, 28, 42, 66, 48, 82, 96, 70, 54, 38, 62, 76, 58, 40, 24, 16],
];

const RANGE_STREAK_DOTS: boolean[][] = [
  [true, true, true, false, true, true, true],
  [false, true, true, true, true, true, true],
  [true, true, true, true, true, true, true],
];

/**
 * Compact, interactive vector iPhone preview for the Hero stage.
 * Fixed proportion avoids tall portrait screenshot overflow while remaining 100% localized & crisp.
 */
export function LivePhonePreview({ t }: { t: SiteStrings }) {
  const [rangeIdx, setRangeIdx] = useState<0 | 1 | 2>(0);
  const bars = RANGE_WAVE_PROFILES[rangeIdx];
  const streakDots = RANGE_STREAK_DOTS[rangeIdx];

  return (
    <div
      role="region"
      aria-label={t.hero.screenAlt}
      className="w-[304px] overflow-hidden rounded-[40px] bg-[#1C1C1E] p-[9px] shadow-[0_36px_84px_-24px_rgba(15,23,42,0.34)] ring-1 ring-black/15 sm:w-[336px]"
    >
      <div className="overflow-hidden rounded-[32px] bg-[#F2F4F8] px-4 pt-3 pb-4 text-left text-[#1D1D1F]">
        {/* Dynamic Island & Status Bar */}
        <div className="flex items-center justify-between px-1 text-[11px] font-semibold">
          <span className="font-num">09:41</span>
          <span aria-hidden="true" className="h-[22px] w-[84px] rounded-full bg-[#0A0A0B]" />
          <span className="flex items-center gap-1 text-[10px] text-[#1D1D1F]/80">
            <span className="inline-block h-2 w-3.5 rounded-[3px] border border-current p-[1px]">
              <span className="block h-full w-full rounded-[1px] bg-[#10B981]" />
            </span>
          </span>
        </div>

        {/* App Nav Bar + Interactive Range Switcher */}
        <div className="mt-3.5 flex items-center justify-between gap-2">
          <span className="text-[17px] font-semibold tracking-tight text-[#1D1D1F]">
            {t.brand}
          </span>
          <div
            role="tablist"
            className="inline-flex items-center gap-0.5 rounded-full bg-black/[0.05] p-0.5 text-[10px] font-medium"
          >
            {t.hero.mock.ranges.map((label, idx) => {
              const active = idx === rangeIdx;
              return (
                <button
                  key={label}
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onClick={() => setRangeIdx(idx as 0 | 1 | 2)}
                  className={`apple-press rounded-full px-2.5 py-1 ${
                    active
                      ? "bg-white text-[#1D1D1F] shadow-2xs"
                      : "text-[#6E6E73] hover:text-[#1D1D1F]"
                  }`}
                >
                  {label}
                </button>
              );
            })}
          </div>
        </div>

        {/* Primary Total Listening Card */}
        <div className="mt-3 rounded-[20px] bg-white p-3.5 shadow-[0_2px_10px_rgba(0,0,0,0.03)]">
          <div className="flex items-start justify-between gap-2">
            <div>
              <div className="text-[11px] font-medium text-[#6E6E73]">
                {t.hero.mock.totalLabel}
              </div>
              <div
                key={`total-${rangeIdx}`}
                className="font-num mt-0.5 whitespace-nowrap text-[20px] leading-tight font-semibold tracking-tight text-[#1D1D1F] sm:text-[23px]"
              >
                {t.hero.mock.totalValues[rangeIdx]}
              </div>
            </div>
            {/* Single-hue blue acoustic bar micro-chart */}
            <div className="flex h-10 items-end gap-[2.5px] pt-1" aria-hidden="true">
              {bars.map((h, i) => (
                <span
                  key={i}
                  className="w-[3px] rounded-full transition-[height] duration-300"
                  style={{
                    height: `${h}%`,
                    backgroundColor: `rgba(0, 113, 227, ${(0.22 + (h / 100) * 0.78).toFixed(2)})`,
                  }}
                />
              ))}
            </div>
          </div>

          <div className="mt-3 grid grid-cols-2 gap-2 border-t border-black/[0.05] pt-2.5 text-[11px]">
            <div>
              <div className="text-[#86868B]">{t.hero.mock.daysLabel}</div>
              <div className="font-num mt-0.5 font-semibold text-[#1D1D1F]">
                {t.hero.mock.daysValues[rangeIdx]}
              </div>
            </div>
            <div>
              <div className="text-[#86868B]">{t.hero.mock.avgDbLabel}</div>
              <div className="font-num mt-0.5 flex items-baseline gap-1 font-semibold text-[#1D1D1F]">
                <span>75 dB</span>
                <span className="text-[10px] font-medium text-[#0D9488]">95%</span>
              </div>
            </div>
          </div>
        </div>

        {/* Compact Bottom 2-Card Row: Streak (amber dots <5%) + Top Gear */}
        <div className="mt-2.5 grid grid-cols-2 gap-2.5">
          <div className="rounded-[18px] bg-white p-3 shadow-[0_2px_10px_rgba(0,0,0,0.03)]">
            <div className="text-[11px] font-medium text-[#6E6E73]">
              {t.hero.mock.streakLabel}
            </div>
            <div className="font-num mt-0.5 text-[17px] font-semibold tracking-tight text-[#1D1D1F]">
              {t.hero.mock.streakValues[rangeIdx]}
            </div>
            <div className="mt-2 flex items-center gap-1" aria-hidden="true">
              {streakDots.map((on, i) => (
                <span
                  key={i}
                  className="size-[7px] rounded-full transition-colors duration-200"
                  style={{
                    backgroundColor: on ? "#F97316" : "#E5E7EB",
                  }}
                />
              ))}
            </div>
          </div>

          <div className="rounded-[18px] bg-white p-3 shadow-[0_2px_10px_rgba(0,0,0,0.03)]">
            <div className="text-[11px] font-medium text-[#6E6E73]">
              {t.hero.mock.topGearLabel}
            </div>
            <div className="mt-1 flex items-center gap-1.5">
              <img
                src="/media/gear-max.png"
                alt="AirPods Max"
                className="size-8 shrink-0 object-contain"
              />
              <div className="min-w-0">
                <div className="truncate text-[10.5px] font-semibold text-[#1D1D1F] sm:text-[11px]">
                  AirPods Max
                </div>
                <div className="font-num text-[10px] text-[#0D9488]">66.5%</div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

// Deterministic 14x7 annual heatmap matrix (0..4 monotonic blue intensity)
const HEATMAP_CELLS: number[] = [
  1, 2, 3, 2, 1, 0, 2, 3, 4, 2, 1, 2, 3, 4,
  2, 3, 4, 3, 2, 1, 3, 2, 3, 4, 2, 1, 2, 3,
  0, 1, 2, 3, 4, 3, 2, 1, 2, 3, 4, 3, 2, 1,
  1, 2, 4, 4, 3, 2, 1, 2, 3, 2, 1, 3, 4, 3,
  2, 1, 2, 3, 2, 1, 0, 2, 4, 3, 2, 2, 3, 2,
  3, 4, 3, 2, 1, 2, 3, 4, 3, 2, 3, 4, 2, 1,
  1, 2, 1, 0, 2, 3, 4, 3, 2, 1, 2, 3, 4, 4,
];

const TREND_BARS = [42, 64, 52, 78, 88, 60, 48, 72, 92, 68, 56, 84];
const TREND_AVG = [48, 56, 58, 66, 74, 68, 62, 68, 78, 74, 68, 76];

/**
 * Compact native vector Annual Heatmap + 7-Day Moving Average visualization for Slide 1.
 * Keeps all 4 carousel slides strictly uniform in height on both mobile and desktop.
 */
export function AcousticHeatmapPreview({ t }: { t: SiteStrings }) {
  const [hoverBar, setHoverBar] = useState<number>(8);

  const cellColors = [
    "rgba(255,255,255,0.06)",
    "rgba(59,130,246,0.28)",
    "rgba(59,130,246,0.5)",
    "rgba(59,130,246,0.74)",
    "rgba(96,165,250,0.98)",
  ];

  // Build SVG polyline points for the 7-day moving average line (warm amber <5%)
  const avgPoints = TREND_AVG.map((v, i) => {
    const x = (i / (TREND_AVG.length - 1)) * 220 + 10;
    const y = 70 - (v / 100) * 56;
    return `${x.toFixed(1)},${y.toFixed(1)}`;
  }).join(" ");

  return (
    <div className="w-full max-w-[312px] rounded-[22px] bg-white/[0.06] p-4 ring-1 ring-white/[0.1] backdrop-blur-md">
      {/* Header + Legend */}
      <div className="flex items-center justify-between text-[11px]">
        <span className="font-medium text-white/90">{t.hero.mock.heatmapTitle}</span>
        <div className="flex items-center gap-1 text-[10px] text-[#9BB7EB]">
          <span>{t.hero.mock.heatmapLegendLow}</span>
          {cellColors.map((c, idx) => (
            <span
              key={idx}
              className="size-2 rounded-[2px]"
              style={{ backgroundColor: c }}
            />
          ))}
          <span>{t.hero.mock.heatmapLegendHigh}</span>
        </div>
      </div>

      {/* 14x7 Monotonic Blue Intensity Grid */}
      <div className="mt-3 grid grid-cols-14 gap-[4px]" aria-hidden="true">
        {HEATMAP_CELLS.map((lvl, idx) => (
          <span
            key={idx}
            className="aspect-square rounded-[3px]"
            style={{ backgroundColor: cellColors[lvl] }}
          />
        ))}
      </div>

      {/* Monthly Bars + Warm Amber 7-Day Moving Average Line */}
      <div className="mt-4 border-t border-white/[0.08] pt-3">
        <div className="mb-1.5 flex items-center justify-between text-[10px] text-[#9BB7EB]">
          <span className="font-num">
            {String(hoverBar + 1).padStart(2, "0")} · {Math.round(TREND_BARS[hoverBar] * 0.9)}
            {t.hero.mock.minPerDaySuffix}
          </span>
          <span className="flex items-center gap-1.5">
            <span className="inline-block h-[2px] w-3 rounded-full bg-[#F59E0B]" />
            <span>{t.hero.mock.avgLineLabel}</span>
          </span>
        </div>

        <div className="relative h-[74px] w-full">
          <svg viewBox="0 0 240 74" className="size-full overflow-visible">
            {TREND_BARS.map((val, i) => {
              const barH = (val / 100) * 56;
              const x = (i / (TREND_BARS.length - 1)) * 220 + 4;
              const active = i === hoverBar;
              return (
                <rect
                  key={i}
                  x={x}
                  y={70 - barH}
                  width="12"
                  height={barH}
                  rx="4"
                  className="cursor-pointer transition-opacity duration-150"
                  fill={active ? "#60A5FA" : "rgba(59,130,246,0.42)"}
                  onMouseEnter={() => setHoverBar(i)}
                  onClick={() => setHoverBar(i)}
                />
              );
            })}
            <polyline
              fill="none"
              stroke="#F59E0B"
              strokeWidth="2"
              strokeLinecap="round"
              strokeLinejoin="round"
              points={avgPoints}
            />
          </svg>
        </div>
      </div>
    </div>
  );
}

/**
 * Apple Signature Sticky Scroll-Told Hardware Chapter:
 * As the visitor scrolls through the 3 acoustic chapters on desktop (or taps on mobile),
 * the pinned hardware stage morphs cleanly between transparent headphones with concentric
 * acoustic waves and blur-bridged transitions.
 */
export function StickyHardwareChapter({ t }: { t: SiteStrings }) {
  const [activeIdx, setActiveIdx] = useState(0);
  const chapterRefs = useRef<(HTMLDivElement | null)[]>([]);

  useEffect(() => {
    const nodes = chapterRefs.current.filter((n): n is HTMLDivElement => n !== null);
    if (nodes.length === 0) return;

    const io = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            const idx = Number(entry.target.getAttribute("data-chapter-idx"));
            if (Number.isFinite(idx)) setActiveIdx(idx);
          }
        }
      },
      { rootMargin: "-38% 0px -38% 0px", threshold: 0.05 },
    );

    nodes.forEach((n) => io.observe(n));
    return () => io.disconnect();
  }, []);

  const currentChapter = t.hardwareStory.chapters[activeIdx] ?? t.hardwareStory.chapters[0];
  const currentGear = GEAR_PROFILES[currentChapter.gearIdx] ?? GEAR_PROFILES[0];

  return (
    <section className="bg-white py-20 sm:py-32">
      <div className="mx-auto max-w-[1024px] px-5 sm:px-6">
        <Reveal>
          <div className="max-w-2xl">
            <h2 className="apple-section-title text-[#1D1D1F]">{t.hardwareStory.title}</h2>
            <p className="mt-3 text-[16px] leading-relaxed text-[#6E6E73] sm:text-[18px]">
              {t.hardwareStory.subtitle}
            </p>
          </div>
        </Reveal>

        <div className="mt-12 grid grid-cols-1 gap-10 lg:mt-16 lg:grid-cols-12 lg:items-start lg:gap-12">
          {/* Pinned / Sticky Hardware Stage (top on mobile, sticky right on desktop) */}
          <div className="lg:sticky lg:top-24 lg:order-2 lg:col-span-6">
            <div className="relative flex aspect-[4/3.6] flex-col items-center justify-center overflow-hidden rounded-[30px] bg-[#F5F5F7] p-6 sm:aspect-[4/4] sm:p-10">
              {/* Concentric Acoustic Field */}
              <svg
                aria-hidden="true"
                viewBox="0 0 400 400"
                className="pointer-events-none absolute inset-0 size-full"
              >
                {[92, 134, 176].map((r, i) => (
                  <circle
                    key={r}
                    cx="200"
                    cy="192"
                    r={r}
                    fill="none"
                    stroke="#0071E3"
                    strokeWidth="1"
                    className="apple-ring-pulse"
                    style={
                      {
                        "--ring-min": (0.14 - i * 0.03).toFixed(2),
                        "--ring-max": (0.28 - i * 0.05).toFixed(2),
                        "--ring-dur": `${5.5 + i * 0.8}s`,
                        "--ring-delay": `${i * 0.5}s`,
                      } as React.CSSProperties
                    }
                  />
                ))}
              </svg>

              {/* Blur-bridged Morphing Transparent Headphone */}
              <div className="relative z-10 flex size-[200px] items-center justify-center sm:size-[260px]">
                <img
                  key={currentGear.id}
                  src={currentGear.image}
                  alt={currentGear.name}
                  className="apple-morph-in size-full object-contain drop-shadow-[0_28px_36px_rgba(0,0,0,0.16)]"
                />
              </div>

              {/* Quiet Hardware Plate */}
              <div className="relative z-10 mt-4 flex flex-col items-center text-center">
                <div className="text-[16px] font-semibold tracking-tight text-[#1D1D1F]">
                  {currentGear.name}
                </div>
                <div className="font-num mt-1 text-[12px] text-[#6E6E73]">
                  {currentGear.modelCode} · {currentChapter.metricValue}
                </div>
              </div>

              {/* Mobile Quick Chapter Dots */}
              <div className="relative z-10 mt-5 flex items-center gap-2 lg:hidden">
                {t.hardwareStory.chapters.map((ch, idx) => (
                  <button
                    key={ch.title}
                    type="button"
                    aria-label={ch.title}
                    onClick={() => setActiveIdx(idx)}
                    className={`h-2 rounded-full transition-all duration-300 ${
                      idx === activeIdx
                        ? "w-6 bg-[#1D1D1F]"
                        : "w-2 bg-[#1D1D1F]/25"
                    }`}
                  />
                ))}
              </div>
            </div>
            <p className="mt-3 text-center text-[12px] text-[#86868B]">
              {t.hardwareStory.catalogBadge}
            </p>
          </div>

          {/* Scroll-Told Narrative Chapters */}
          <div className="space-y-4 lg:order-1 lg:col-span-6 lg:space-y-6">
            {t.hardwareStory.chapters.map((ch, idx) => {
              const active = idx === activeIdx;
              return (
                <div
                  key={ch.title}
                  ref={(el) => {
                    chapterRefs.current[idx] = el;
                  }}
                  data-chapter-idx={idx}
                  onClick={() => setActiveIdx(idx)}
                  className={`apple-press cursor-pointer rounded-[24px] p-6 transition-colors duration-300 sm:p-8 lg:min-h-[210px] ${
                    active
                      ? "bg-[#F5F5F7] text-[#1D1D1F]"
                      : "bg-transparent text-[#1D1D1F]/45 hover:text-[#1D1D1F]/75"
                  }`}
                >
                  <h3 className="text-[21px] leading-[1.2] font-semibold tracking-[-0.02em] sm:text-[26px]">
                    {ch.title}
                  </h3>
                  <p className="mt-2.5 text-[14px] leading-relaxed text-[#515154] sm:text-[15px]">
                    {ch.body}
                  </p>
                  <div className="mt-4 border-t border-black/[0.07] pt-3.5">
                    <div className="text-[11px] text-[#86868B]">{ch.metricLabel}</div>
                    <div className="font-num mt-0.5 text-[15px] font-semibold text-[#0071E3]">
                      {ch.metricValue}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </div>
    </section>
  );
}
