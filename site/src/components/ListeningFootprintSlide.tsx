import { useEffect, useId, useMemo, useRef, useState } from "react";
import { AcousticAtmosphere, OpticalGrid } from "@/components/OpticalBackdrops";
import { GlassCard } from "@/components/liquid-glass/glass-card";
import { useMediaQuery } from "@/hooks/use-media-query";
import type { LocaleCode, SiteStrings } from "@/lib/i18n";
import { ALL_HISTORY_DEMO } from "@/lib/showcase-data";

// 365 demo days grouped into 98 consecutive 3–4 day periods (min/day); detail chart uses the last 12 days.
const periodMeans = [
  18, 42, 67, 42, 18, 0, 42, 67, 89, 42, 18, 42, 67, 89,
  42, 67, 89, 67, 42, 18, 67, 89, 67, 89, 42, 18, 67, 89,
  0, 18, 42, 67, 89, 67, 42, 18, 42, 67, 89, 67, 42, 18,
  18, 42, 89, 89, 67, 42, 18, 67, 89, 89, 67, 42, 18, 67,
  42, 18, 42, 67, 42, 18, 0, 42, 89, 67, 42, 18, 42, 89,
  67, 89, 67, 42, 18, 42, 67, 89, 67, 89, 42, 67, 89, 67,
  18, 42, 18, 0, 42, 67, 89, 67, 42, 67, 89, 89, 67, 89,
];
const dailyMinutes = [32, 0, 58, 47, 83, 92, 42, 64, 52, 78, 88, 60, 48, 72, 92, 68, 56, 84];
const yearDays = 365;
const detailStart = yearDays - dailyMinutes.length;
const dateAt = (day: number) => new Date(Date.UTC(2025, 10, 16 + day));
const colors = ["#25324a", "#30558c", "#376bb5", "#4484de", "#60a5fa"];

const periods = periodMeans.map((typicalMinutes, i) => {
  const start = Math.floor(i * yearDays / periodMeans.length);
  const end = Math.floor((i + 1) * yearDays / periodMeans.length);
  let total = 0;
  for (let day = start; day < end; day++) total += dailyMinutes[day - detailStart] ?? typicalMinutes;
  const mean = total / (end - start);
  return { start: dateAt(start), end: dateAt(end - 1), mean, color: colors[Math.ceil(mean / 25)] };
});
const periodRows = Array.from({ length: 7 }, (_, row) => periods.slice(row * 14, (row + 1) * 14));
const detailDays = dailyMinutes.slice(6).map((minutes, i) => ({
  minutes,
  date: dateAt(detailStart + 6 + i),
  mean: dailyMinutes.slice(i, i + 7).reduce((sum, day) => sum + day, 0) / 7,
}));
const barY = (minutes: number) => 70 - minutes * 0.56;
const meanPoints = detailDays.map((day, i) => `${i * 20 + 10},${barY(day.mean)}`).join(" ");
const totalHours = Math.round(ALL_HISTORY_DEMO.weekdayMinutes.reduce((sum, day) => sum + day, 0) / 60);

type Props = { t: SiteStrings; locale: LocaleCode };

function FootprintStats({ t, locale }: Props) {
  const ref = useRef<HTMLDListElement>(null);
  const played = useRef(false);
  const [progress, setProgress] = useState(1);
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");
  const labels = t.highlights;
  const percent = useMemo(() => new Intl.NumberFormat(locale, { style: "percent" }), [locale]);

  useEffect(() => {
    if (reducedMotion) return setProgress(1);
    if (played.current || !ref.current || !("IntersectionObserver" in window)) return;
    let frame = 0;
    const observer = new IntersectionObserver(([entry]) => {
      if (!entry.isIntersecting || entry.intersectionRatio < 0.35) return;
      observer.disconnect();
      played.current = true;
      const start = performance.now();
      const tick = (now: number) => {
        const elapsed = Math.min(1, (now - start) / 900);
        setProgress(elapsed === 1 ? 1 : 1 - 2 ** (-10 * elapsed));
        if (elapsed < 1) frame = requestAnimationFrame(tick);
      };
      setProgress(0);
      frame = requestAnimationFrame(tick);
    }, { threshold: 0.35 });
    observer.observe(ref.current);
    return () => { observer.disconnect(); cancelAnimationFrame(frame); };
  }, [reducedMotion]);

  const stats = [
    { label: labels.slide1Stat1Label, value: (p: number) => `${Math.round(totalHours * p)}${labels.slide1Stat1Suffix}` },
    { label: labels.slide1Stat2Label, value: (p: number) => percent.format(ALL_HISTORY_DEMO.below80Fraction * p) },
  ];
  return (
    <dl ref={ref} className="mt-5 grid grid-cols-2 gap-4 border-t border-white/[0.12] pt-4">
      {stats.map(({ label, value }, i) => (
        <div key={label} className="flex flex-col">
          <dt className="text-[12px] text-[#9BB7EB]">{label}</dt>
          <dd className={`font-num order-first text-[24px] font-semibold tracking-tight ${i === 1 ? "text-[#5EEAD4]" : "text-white"}`}>
            <span aria-hidden="true">{value(progress)}</span><span className="sr-only">{value(1)}</span>
          </dd>
        </div>
      ))}
    </dl>
  );
}

function FootprintChart({ t, locale }: Props) {
  const id = useId();
  const [inspected, setInspected] = useState<number | null>(null);
  const [selectedDay, setSelectedDay] = useState(8);
  const labels = t.highlights;
  const { date, periodDate, minutes, quantity } = useMemo(() => ({
    date: new Intl.DateTimeFormat(locale, { month: "short", day: "numeric", timeZone: "UTC" }),
    periodDate: new Intl.DateTimeFormat(locale, { year: "numeric", month: "short", day: "numeric", timeZone: "UTC" }),
    minutes: new Intl.NumberFormat(locale, { style: "unit", unit: "minute", maximumFractionDigits: 1 }),
    quantity: new Intl.NumberFormat(locale, { maximumFractionDigits: 1 }),
  }), [locale]);
  const periodLabels = useMemo(
    () => periods.map((p) => `${periodDate.formatRange(p.start, p.end)} · ${quantity.format(p.mean)}${labels.minPerDaySuffix}`),
    [periodDate, quantity, labels.minPerDaySuffix],
  );
  const active = detailDays[selectedDay];

  return (
    <GlassCard tint={0.54} blur={4} className="w-full max-w-[324px] rounded-[24px] p-4">
      <figure className="m-0">
      <figcaption className="flex flex-wrap items-center justify-between gap-x-2 gap-y-1 text-[11px]">
        <span id={`${id}-year`} className="font-medium text-white/90">{labels.heatmapTitle}</span>
        <span aria-hidden="true" className="flex items-center gap-1 text-[10px] text-[#9BB7EB]">
          {labels.heatmapLegendLow}
          {colors.map((color) => <span key={color} className="size-2 rounded-[2px]" style={{ backgroundColor: color }} />)}
          {labels.heatmapLegendHigh}
        </span>
      </figcaption>
      <div className="relative mt-2" onPointerLeave={(e) => { if (e.pointerType === "mouse") setInspected(null); }}
        onBlur={(e) => { if (!e.currentTarget.contains(e.relatedTarget)) setInspected(null); }}
        onKeyDown={(e) => { if (e.key === "Escape") setInspected(null); }}>
        <table aria-labelledby={`${id}-year`} className="w-full table-fixed border-separate border-spacing-1">
          <tbody>{periodRows.map((row, r) => (
            <tr key={r}>{row.map((period, c) => {
              const index = r * 14 + c;
              return (
                <td key={index} className="p-0">
                  <label className="relative block cursor-pointer" onPointerEnter={(e) => { if (e.pointerType === "mouse") setInspected(index); }}>
                    <input type="radio" name={`${id}-period`} defaultChecked={index === 0} aria-label={periodLabels[index]}
                      onChange={() => setInspected(index)} onFocus={() => setInspected(index)} onClick={() => setInspected(index)}
                      className="peer absolute -inset-0.5 cursor-pointer opacity-0" />
                    <span aria-hidden="true" className={`pointer-events-none block aspect-square rounded-[3px] forced-color-adjust-none peer-focus-visible:outline-2 peer-focus-visible:outline-white ${inspected === index ? "ring-1 ring-white" : ""}`} style={{ backgroundColor: period.color }} />
                  </label>
                </td>
              );
            })}</tr>
          ))}</tbody>
        </table>
        {inspected !== null && <span aria-hidden="true" className="pointer-events-none absolute inset-x-0 bottom-full rounded-md bg-[#16233C] px-1 text-center text-[11px] text-white">{periodLabels[inspected]}</span>}
      </div>
      <div className="mt-3 border-t border-white/[0.08] pt-3">
        <div className="font-num mb-1.5 flex flex-wrap items-center justify-between gap-x-2 text-[10px] text-[#BFD3F8]">
          <span>{date.format(active.date)} · {minutes.format(active.minutes)}</span>
          <span className="inline-flex items-center gap-1.5"><span aria-hidden="true" className="h-0.5 w-3 rounded-full bg-[#F59E0B]" />{labels.averageLabel} {minutes.format(active.mean)}</span>
        </div>
        <fieldset className="relative h-[74px]" aria-label={`${labels.dailyDemoTitle} · ${labels.chooseDay}`}>
          <svg aria-hidden="true" viewBox="0 0 240 74" preserveAspectRatio="none" className="size-full">
            {detailDays.map((day, i) => <rect key={i} x={i * 20 + 4} y={barY(day.minutes)} width="12" height={70 - barY(day.minutes)} rx="4" fill={i === selectedDay ? "#60A5FA" : "#376BB5"} />)}
            <polyline fill="none" stroke="#F59E0B" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" points={meanPoints} />
          </svg>
          <div dir="ltr" className="absolute inset-0 grid grid-cols-12">
            {detailDays.map((day, i) => (
              <label key={i} className="relative cursor-pointer" onPointerEnter={(e) => { if (e.pointerType === "mouse") setSelectedDay(i); }}>
                <input type="radio" name={`${id}-day`} checked={selectedDay === i} onChange={() => setSelectedDay(i)}
                  aria-label={`${date.format(day.date)}, ${minutes.format(day.minutes)}, ${labels.averageLabel} ${minutes.format(day.mean)}`}
                  className="peer absolute inset-0 size-full cursor-pointer opacity-0" />
                <span aria-hidden="true" className="pointer-events-none absolute inset-0 rounded peer-focus-visible:outline-2 peer-focus-visible:outline-white" />
              </label>
            ))}
          </div>
        </fieldset>
      </div>
      </figure>
    </GlassCard>
  );
}

export function ListeningFootprintSlide({ t, locale }: Props) {
  return (
    <article
      id="highlight-card-1"
      aria-labelledby="footprint-heading"
      className="instrument-panel relative isolate overflow-hidden rounded-[28px] bg-[#061024] text-white ring-1 ring-white/[0.09]"
    >
      <AcousticAtmosphere variant="dark-footprint" />
      <OpticalGrid cols={19} rows={11} cellSize={44} tone="dark" className="opacity-70" />
      <div className="instrument-copy relative z-10 w-full min-w-0 max-w-md">
        <h3 id="footprint-heading" className="text-[28px] leading-[1.12] font-semibold tracking-[-0.028em] sm:text-[38px]">
          {t.highlights.slide1Title1}<br />{t.highlights.slide1Title2}
        </h3>
        <p className="mt-3.5 text-[15px] leading-relaxed text-[#BFD3F8] sm:text-[16px]">{t.highlights.slide1Body}</p>
        <FootprintStats t={t} locale={locale} />
      </div>
      <div className="relative z-10 flex w-full min-w-0 items-center justify-center"><FootprintChart t={t} locale={locale} /></div>
    </article>
  );
}
