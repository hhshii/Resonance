import { useState } from "react";
import { AcousticAtmosphere, OpticalGrid } from "@/components/OpticalBackdrops";
import { GlassCard } from "@/components/liquid-glass/glass-card";
import { GlassTabs } from "@/components/liquid-glass/glass-tabs";
import type { SiteStrings } from "@/lib/i18n";
import { ALL_HISTORY_DEMO, GEAR_PROFILES } from "@/lib/showcase-data";

type RangeId = "all" | "30d" | "7d";

interface PreviewRange {
  id: RangeId;
  days: number;
  recordedDays: number;
  weekdayMinutes: number[];
  deviceMinutes: number[];
}

const PREVIEW_RANGES: PreviewRange[] = [
  { id: "all", ...ALL_HISTORY_DEMO },
  { id: "30d", days: 30, recordedDays: 27, weekdayMinutes: [410, 535, 360, 415, 351, 389, 440], deviceMinutes: [1190, 1420, 190, 100] },
  { id: "7d", days: 7, recordedDays: 7, weekdayMinutes: [65, 110, 90, 150, 80, 102, 108], deviceMinutes: [390, 225, 60, 30] },
];

export function AcousticConsole({ t }: { t: SiteStrings }) {
  const [rangeId, setRangeId] = useState<RangeId>("all");
  const range = PREVIEW_RANGES.find((item) => item.id === rangeId) ?? PREVIEW_RANGES[0];
  const total = range.weekdayMinutes.reduce((sum, minutes) => sum + minutes, 0);
  const peak = Math.max(...range.weekdayMinutes);
  const topMinutes = Math.max(...range.deviceMinutes);
  const topGear = GEAR_PROFILES[range.deviceMinutes.indexOf(topMinutes)];
  const topShare = Math.round((topMinutes / Math.max(1, total)) * 100);
  const labels = t.hero.mock;

  const rangeOptions = [
    { value: "all" as const, label: labels.ranges[0] },
    { value: "30d" as const, label: labels.ranges[1] },
    { value: "7d" as const, label: labels.ranges[2] },
  ];

  return (
    <div
      role="region"
      aria-label={t.hero.screenAlt}
      className="relative isolate flex min-w-0 flex-col justify-center overflow-hidden px-5 py-12 sm:px-10 sm:py-16 lg:px-12 xl:px-16"
    >
      <AcousticAtmosphere variant="hero" />
      <OpticalGrid cols={17} rows={13} cellSize={40} tone="auto" />

      <svg
        aria-hidden="true"
        viewBox="0 0 560 560"
        className="pointer-events-none absolute top-1/2 left-1/2 -z-10 size-[520px] -translate-x-1/2 -translate-y-1/2 opacity-70"
        fill="none"
      >
        {[132, 188, 244].map((radius, idx) => (
          <circle
            key={radius}
            cx="280"
            cy="280"
            r={radius}
            stroke="currentColor"
            strokeWidth="1"
            className="text-[#0071E3]"
            strokeOpacity={0.22 - idx * 0.05}
          />
        ))}
      </svg>

      <div className="relative z-10 mx-auto flex w-full max-w-[440px] flex-col gap-4 lg:max-w-[520px]">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <span className="font-mono text-[12px] font-medium text-(--fg-muted)">{labels.demoLabel}</span>
          <GlassTabs
            aria-label={labels.rangeLabel}
            size="sm"
            value={rangeId}
            onValueChange={setRangeId}
            options={rangeOptions}
          />
        </div>

        <GlassCard refract={false} tint={0.76} blur={4} className="rounded-[28px] p-5 sm:p-6">
          <div className="flex flex-wrap items-end justify-between gap-4">
            <div aria-live="polite" aria-atomic="true">
              <p className="text-[12px] font-medium text-(--fg-muted)">{labels.totalLabel}</p>
              <p className="font-num mt-1 text-[34px] leading-none font-semibold tracking-[-0.04em] text-(--fg) sm:text-[42px]">
                {t.formatMinutes(total)}
              </p>
            </div>

            <div
              role="img"
              aria-label={`${labels.weekdays}: ${range.weekdayMinutes.map(t.formatMinutes).join(", ")}`}
              className="grid shrink-0 justify-items-end"
            >
              <div className="flex h-11 items-end gap-[5px]" aria-hidden="true">
                {range.weekdayMinutes.map((minutes, index) => (
                  <span
                    key={index}
                    className="h-full w-1.5 origin-bottom rounded-full bg-(--accent) transition-transform duration-[380ms] ease-(--showcase-ease) motion-reduce:transition-none"
                    style={{ transform: `scaleY(${Math.max(0.18, minutes / peak)})` }}
                  />
                ))}
              </div>
              <span className="mt-1.5 font-mono text-[10px] text-(--fg-muted)">{labels.weekdays}</span>
            </div>
          </div>

          <dl className="mt-5 grid grid-cols-2 gap-3 border-t border-black/[0.08] pt-4 text-[12px] dark:border-white/[0.1]">
            <div>
              <dt className="text-(--fg-muted)">{labels.daysLabel}</dt>
              <dd className="font-num mt-0.5 text-[15px] font-semibold text-(--fg)">
                {labels.daysRatio(range.recordedDays, range.days)}
              </dd>
            </div>
            <div>
              <dt className="text-(--fg-muted)">{labels.averageLabel}</dt>
              <dd className="font-num mt-0.5 text-[15px] font-semibold text-(--fg)">
                {t.formatMinutes(Math.round(total / range.recordedDays))}
              </dd>
            </div>
          </dl>
        </GlassCard>

        <GlassCard refract={false} tint={0.74} blur={4} className="flex items-center gap-4 rounded-[24px] p-4 sm:p-5">
          <img src={topGear.image} alt="" className="size-16 shrink-0 object-contain sm:size-[72px]" />
          <div className="min-w-0 flex-1">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-[11px] font-medium text-(--fg-muted)">{labels.topGearLabel}</span>
              <span className="font-mono text-[11px] font-medium text-(--accent) tabular-nums">{topShare}%</span>
            </div>
            <p className="mt-0.5 truncate text-[16px] font-semibold tracking-[-0.015em] text-(--fg)">{topGear.name}</p>
            <p className="font-num mt-0.5 text-[13px] text-(--fg-muted)">{t.formatMinutes(topMinutes)}</p>
            <span aria-hidden="true" className="mt-2.5 block h-1 overflow-hidden rounded-full bg-black/[0.08] dark:bg-white/[0.12]">
              <span
                className="block h-full origin-left rounded-full bg-(--accent) transition-transform duration-280 ease-(--apple-ease) motion-reduce:transition-none"
                style={{ transform: `scaleX(${topShare / 100})` }}
              />
            </span>
          </div>
        </GlassCard>
      </div>
    </div>
  );
}
