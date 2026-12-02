import { useEffect, useId, useRef, useState } from "react";
import type { SiteStrings } from "@/lib/i18n";
import { ALL_HISTORY_DEMO, GEAR_PROFILES, type GearProfile } from "@/lib/showcase-data";
import { observeEntrance } from "@/lib/observe-entrance";
import "./acoustic-heatmap.css";

/**
 * Hairline 2px Apple Blue scroll progress indicator tucked beneath the sticky Local Nav.
 */
export function ScrollProgressBar() {
  const barRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    const bar = barRef.current;
    if (!bar || (
      CSS.supports("animation-timeline: scroll(root block)") &&
      CSS.supports("animation-range: 24px 100%")
    )) return;

    const start = 24;
    let range = 1;
    let raf = 0;
    const update = () => {
      raf = 0;
      const progress = Math.min(1, Math.max(0, (window.scrollY - start) / range));
      bar.style.transform = `scaleX(${progress})`;
    };
    const onScroll = () => {
      if (!raf) raf = requestAnimationFrame(update);
    };
    const measure = () => {
      const doc = document.documentElement;
      range = Math.max(1, doc.scrollHeight - doc.clientHeight - start);
      onScroll();
    };
    const observer = new ResizeObserver(measure);
    observer.observe(document.body);
    measure();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", measure);
    return () => {
      observer.disconnect();
      if (raf) cancelAnimationFrame(raf);
      window.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", measure);
    };
  }, []);

  return (
    <div
      aria-hidden="true"
      className="pointer-events-none absolute inset-x-0 bottom-0 h-[2px] overflow-hidden"
    >
      <div
        ref={barRef}
        className="nav-reading-progress h-full w-full origin-left bg-[#0071E3]"
      />
    </div>
  );
}

export function Reveal({
  children,
  className = "",
  order = 0,
}: {
  children: React.ReactNode;
  className?: string;
  order?: number;
}) {
  return (
    <div
      ref={observeEntrance}
      style={order ? ({ "--entry-delay": `${order * 30}ms` } as React.CSSProperties) : undefined}
      className={`apple-reveal ${className}`}
    >
      <div className="reveal-content h-full">{children}</div>
    </div>
  );
}

// Three nested windows of the same synthetic history. Weekdays run Monday–Sunday.
const PREVIEW_RANGES = [
  ALL_HISTORY_DEMO,
  {
    days: 30, recordedDays: 27,
    weekdayMinutes: [410, 535, 360, 415, 351, 389, 440],
    deviceMinutes: [1190, 1420, 190, 100],
  },
  {
    days: 7, recordedDays: 7,
    weekdayMinutes: [65, 110, 90, 150, 80, 102, 108],
    deviceMinutes: [390, 225, 60, 30],
  },
];

/**
 * Compact, interactive vector iPhone preview for the Hero stage.
 * Fixed proportion avoids tall portrait screenshot overflow while remaining 100% localized & crisp.
 */
export function LivePhonePreview({ t }: { t: SiteStrings }) {
  const rangeGroup = useId();
  const [rangeIdx, setRangeIdx] = useState(0);
  const range = PREVIEW_RANGES[rangeIdx];
  const total = range.weekdayMinutes.reduce((sum, minutes) => sum + minutes, 0);
  const peak = Math.max(...range.weekdayMinutes);
  const topMinutes = Math.max(...range.deviceMinutes);
  const topGear = GEAR_PROFILES[range.deviceMinutes.indexOf(topMinutes)];
  const labels = t.hero.mock;

  return (
    <div
      role="region"
      aria-label={t.hero.screenAlt}
      className="w-[304px] overflow-hidden rounded-[40px] bg-[#1C1C1E] p-[9px] shadow-[0_36px_84px_-24px_rgba(15,23,42,0.34)] ring-1 ring-black/15 sm:w-[336px]"
    >
      <div className="overflow-hidden rounded-[32px] bg-[#F2F4F8] px-4 pt-3 pb-4 text-left text-[#1D1D1F]">
        {/* Dynamic Island & Status Bar */}
        <div aria-hidden="true" className="flex items-center justify-between px-1 text-[11px] font-semibold">
          <span className="font-num">09:41</span>
          <span aria-hidden="true" className="h-[22px] w-[84px] rounded-full bg-[#0A0A0B]" />
          <span className="flex items-center gap-1 text-[10px] text-[#1D1D1F]/80">
            <span className="inline-block h-2 w-3.5 rounded-[3px] border border-current p-[1px]">
              <span className="block h-full w-full rounded-[1px] bg-[#10B981]" />
            </span>
          </span>
        </div>

        {/* App Nav Bar + Interactive Range Switcher */}
        <div className="mt-3.5 flex flex-wrap items-center justify-between gap-2">
          <span className="min-w-0 text-[13px] font-semibold tracking-tight text-[#1D1D1F]">
            {labels.demoLabel}
          </span>
          <div
            role="radiogroup"
            aria-label={labels.rangeLabel}
            className="relative isolate inline-grid shrink-0 grid-cols-3 grid-rows-1 rounded-full bg-black/[0.05] p-0.5 text-[10px] font-medium"
            onKeyDown={(event) => {
              if (event.key !== "Home" && event.key !== "End") return;
              event.preventDefault();
              const radios = event.currentTarget.querySelectorAll<HTMLInputElement>("input");
              const index = event.key === "Home" ? 0 : radios.length - 1;
              radios[index].focus({ preventScroll: true });
              setRangeIdx(index);
            }}
          >
            <span
              aria-hidden="true"
              data-range-indicator
              className="pointer-events-none absolute inset-0 col-[1/2] row-[1/2] rounded-full bg-white shadow-2xs motion-safe:transition-transform motion-safe:duration-[360ms] motion-safe:ease-(--apple-spring-out)"
              style={{ transform: `translateX(${rangeIdx * 100}%)` }}
            />
            {labels.ranges.map((label, idx) => (
              <label key={idx} className="relative grid min-h-7 cursor-pointer place-items-center px-2">
                <input
                  type="radio"
                  name={rangeGroup}
                  checked={idx === rangeIdx}
                  onChange={() => setRangeIdx(idx)}
                  className="peer absolute inset-0 h-full w-full cursor-pointer opacity-0"
                />
                <span className="pointer-events-none whitespace-nowrap rounded-full text-[#6E6E73] peer-checked:text-[#1D1D1F] peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-[#0071E3] motion-safe:transition-transform motion-safe:peer-active:scale-95 forced-colors:peer-checked:underline">
                  {label}
                </span>
              </label>
            ))}
          </div>
        </div>

        {/* Primary Total Listening Card */}
        <div className="mt-3 rounded-[20px] bg-white p-3.5 shadow-[0_2px_10px_rgba(0,0,0,0.03)]">
          <div className="flex flex-wrap items-start justify-between gap-2">
            <div aria-live="polite" aria-atomic="true">
              <div className="text-[11px] font-medium text-[#6E6E73]">
                {labels.totalLabel}
              </div>
              <div
                className="font-num mt-0.5 whitespace-nowrap text-[20px] leading-tight font-semibold tracking-tight text-[#1D1D1F] sm:text-[23px]"
              >
                {t.formatMinutes(total)}
              </div>
            </div>
            <div
              role="img"
              aria-label={`${labels.weekdays}: ${range.weekdayMinutes.map(t.formatMinutes).join(", ")}`}
              className="grid shrink-0 justify-items-end"
            >
              <div className="flex h-7 items-end gap-[3px]" aria-hidden="true">
                {range.weekdayMinutes.map((minutes, index) => (
                  <span
                    key={index}
                    className="h-full w-1 origin-bottom rounded-full bg-[#0071E3] transition-transform duration-[380ms] ease-(--showcase-ease) motion-reduce:transition-none"
                    style={{ transform: `scaleY(${minutes / peak})` }}
                  />
                ))}
              </div>
              <span className="mt-1 text-[9px] text-[#515154]">{labels.weekdays}</span>
            </div>
          </div>

          <div className="mt-3 grid grid-cols-2 gap-2 border-t border-black/[0.05] pt-2.5 text-[11px]">
            <div>
              <div className="text-[#6E6E73]">{labels.daysLabel}</div>
              <div className="font-num mt-0.5 font-semibold text-[#1D1D1F]">
                {labels.daysRatio(range.recordedDays, range.days)}
              </div>
            </div>
            <div>
              <div className="text-[#6E6E73]">{labels.averageLabel}</div>
              <div className="font-num mt-0.5 font-semibold text-[#1D1D1F]">
                {t.formatMinutes(Math.round(total / range.recordedDays))}
              </div>
            </div>
          </div>
        </div>

        <div className="mt-2.5 flex items-center gap-3 rounded-[18px] bg-white p-3 shadow-[0_2px_10px_rgba(0,0,0,0.03)]">
          <img src={topGear.image} alt="" className="size-10 shrink-0 object-contain" />
          <div className="min-w-0">
            <div className="text-[11px] font-medium text-[#6E6E73]">{labels.topGearLabel}</div>
            <div className="mt-0.5 text-[13px] font-semibold">{topGear.name}</div>
            <div className="font-num text-[11px] text-[#515154]">{t.formatMinutes(topMinutes)}</div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function GearArtwork({ gear, className }: { gear: GearProfile; className: string }) {
  return (
    <div role="img" aria-label={gear.name} className={`relative ${className}`}>
      {GEAR_PROFILES.map((profile) => (
        <img
          key={profile.id}
          src={profile.image}
          alt=""
          className={`pointer-events-none absolute inset-0 size-full object-contain transition-opacity duration-500 ease-(--showcase-ease) motion-reduce:transition-none ${
            profile.id === gear.id ? "opacity-100" : "opacity-0"
          }`}
        />
      ))}
    </div>
  );
}
