import { Activity, useEffect, useRef, useState } from "react";
import { flushSync } from "react-dom";
import { ArrowDownRight, ChevronRight, Lock } from "lucide-react";
import { Link, useLocation } from "react-router";
import { AcousticConsole } from "@/components/AcousticConsole";
import { AcousticPersonaSlide } from "@/components/AcousticPersonaSlide";
import { GearArtwork, PrivacyCardsGrid } from "@/components/AppleEffects";
import { CircadianDialSlide } from "@/components/CircadianDialSlide";
import { FaqList } from "@/components/FaqList";
import { ListeningFootprintSlide } from "@/components/ListeningFootprintSlide";
import { AcousticAtmosphere, OpticalGrid, RailRivet } from "@/components/OpticalBackdrops";
import { SupportContact } from "@/components/SupportContact";
import { GlassCard } from "@/components/liquid-glass/glass-card";
import { GlassSlideToConfirm } from "@/components/liquid-glass/glass-slide-to-confirm";
import { isSweepPlaying, pullPage, SWEEP, sweepFrom, sweepPage, whenSweepFinishes } from "@/components/liquid-glass/glass-sweep";
import { GlassTabs } from "@/components/liquid-glass/glass-tabs";
import { GLASS_COPY } from "@/lib/glass-copy";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import { observeEntrance } from "@/lib/observe-entrance";
import { APP_STORE_URL, formatHourRange, GEAR_PROFILES } from "@/lib/showcase-data";

const posterMinutes = GEAR_PROFILES[0].hourlyMinutes;
const posterMax = Math.max(1, ...posterMinutes);
const LANDING_ENTRANCE_KEY = "resonance:landing-entered";

const POSTER_THEMES = [
  { id: "obsidian", swatch: "#111827", glow: "rgba(59,130,246,0.34)", bg: "linear-gradient(180deg, #111B2E 0%, #070C17 100%)", text: "#FFFFFF", muted: "rgba(255,255,255,0.58)", barActive: "#3B82F6", barIdle: "rgba(255,255,255,0.22)" },
  { id: "alabaster", swatch: "#F3F4F6", glow: "rgba(226,232,240,0.28)", bg: "linear-gradient(180deg, #FFFFFF 0%, #F1F5F9 100%)", text: "#111827", muted: "rgba(17,24,39,0.52)", barActive: "#0071E3", barIdle: "rgba(17,24,39,0.14)" },
  { id: "cobalt", swatch: "#1242A8", glow: "rgba(37,99,235,0.42)", bg: "linear-gradient(180deg, #1750C8 0%, #0A2569 100%)", text: "#FFFFFF", muted: "rgba(219,234,254,0.75)", barActive: "#93C5FD", barIdle: "rgba(255,255,255,0.24)" },
  { id: "terracotta", swatch: "#C0482A", glow: "rgba(234,88,12,0.38)", bg: "linear-gradient(180deg, #BA4629 0%, #632112 100%)", text: "#FFFFFF", muted: "rgba(255,237,213,0.72)", barActive: "#FDE68A", barIdle: "rgba(255,255,255,0.24)" },
  { id: "titanium", swatch: "#525866", glow: "rgba(148,163,184,0.3)", bg: "linear-gradient(180deg, #474D59 0%, #20242C 100%)", text: "#FFFFFF", muted: "rgba(228,228,231,0.7)", barActive: "#60A5FA", barIdle: "rgba(255,255,255,0.24)" },
] as const;

const readingWave = [
  2, 3, 5, 3, 8, 14, 7, 4, 11, 17, 10, 5, 3, 6, 12, 8, 4, 2, 5, 9, 15,
  11, 6, 3, 7, 12, 8, 5, 3, 6, 10, 7, 4, 2, 4, 6, 3, 2,
].map((height, i) => `M${i * 5 + 2} ${18 - height}v${height * 2}`).join(" ");

type InstrumentTab = "footprint" | "rhythm" | "persona" | "gear" | "poster";

function hangEndPunctuation(text: string) {
  if (!/[，。、]$/u.test(text)) return text;

  // The trailing space in full-width punctuation skews the visual center.
  return <>{text.slice(0, -1)}<span className="-me-[0.6em]">{text.slice(-1)}</span></>;
}

interface HomePageProps {
  locale: LocaleCode;
  unlocked: boolean;
  onUnlock: () => void;
}

export function HomePage({ locale, unlocked, onUnlock }: HomePageProps) {
  const t = STRINGS[locale];
  const glassCopy = GLASS_COPY[locale];
  const { hash } = useLocation();
  const isUnlocked = unlocked || Boolean(hash);
  useEffect(() => { document.title = t.pageTitle; }, [t.pageTitle]);

  const [activeInstrument, setActiveInstrument] = useState<InstrumentTab>("footprint");
  const [gearIdx, setGearIdx] = useState(0);
  const [posterThemeIdx, setPosterThemeIdx] = useState(0);
  const [playLandingEntrance, setPlayLandingEntrance] = useState(() => {
    try {
      return sessionStorage.getItem(LANDING_ENTRANCE_KEY) !== "1";
    } catch {
      return true;
    }
  });
  const sliderRef = useRef<HTMLDivElement>(null);

  function finishLandingEntrance() {
    if (!playLandingEntrance) return;
    setPlayLandingEntrance(false);
    try {
      sessionStorage.setItem(LANDING_ENTRANCE_KEY, "1");
    } catch {
      // The entrance can still finish when storage is unavailable.
    }
  }

  async function confirmUnlock() {
    const slider = sliderRef.current?.querySelector('[role="slider"]');
    if (!slider) {
      onUnlock();
      return;
    }
    if (isSweepPlaying()) await whenSweepFinishes();
    if (!slider.isConnected) return;
    const change = () => {
      if (slider.isConnected) flushSync(onUnlock);
    };
    const work = new Promise<void>((resolve) => window.setTimeout(resolve, SWEEP.gather));
    const played = sweepPage({
      ...sweepFrom(slider, "center"),
      under: null,
      colors: null,
      tune: { edge: 30, tones: 0.15, linger: 0.3, sink: 1, beat: 380 },
      work,
      change,
    });
    if (played) return work;
    window.setTimeout(change, 520);
  }

  useEffect(() => {
    if (isUnlocked) return;
    const slider = sliderRef.current?.querySelector('[role="slider"]');
    if (slider) return pullPage(slider, "center");
  }, [isUnlocked]);

  const activeGear = GEAR_PROFILES[gearIdx];
  const peakHour = activeGear.hourlyMinutes.indexOf(Math.max(...activeGear.hourlyMinutes));
  const activePosterTheme = POSTER_THEMES[posterThemeIdx];
  const gearSpecs = [
    [t.hero.mock.totalLabel, t.formatMinutes(activeGear.totalMinutes)],
    [t.highlights.gearPeakLabel, formatHourRange(peakHour)],
    [t.highlights.gearLevelLabel, `${activeGear.leqDb} dB(A)`],
    [t.highlights.gearSpanLabel, activeGear.spanDays.toLocaleString(locale, { style: "unit", unit: "day", unitDisplay: "short" })],
  ];

  const instrumentOptions: { value: InstrumentTab; label: string }[] = [
    { value: "footprint", label: t.highlights.features[0] },
    { value: "rhythm", label: t.highlights.features[1] },
    { value: "persona", label: glassCopy.personaTabLabel },
    { value: "gear", label: t.highlights.features[2] },
    { value: "poster", label: t.highlights.features[3] },
  ];

  const landing = !isUnlocked && (
      <section
        data-landing-enter={playLandingEntrance ? "" : undefined}
        className="relative flex min-h-full bg-(--bg) text-(--fg)"
        onPointerDownCapture={finishLandingEntrance}
        onFocusCapture={finishLandingEntrance}
      >
        <div className="glass-rail-shell relative flex flex-col items-center justify-center px-5 py-[clamp(1.5rem,5svh,3rem)] text-center sm:px-10">
          <h1 className="glass-display landing-headline relative z-10 w-full text-(--fg)">
            <span className="block">{hangEndPunctuation(t.hero.headlineLine1)}</span>
            {locale.startsWith("zh") || locale === "ja" ? "" : " "}
            <span className="block">{hangEndPunctuation(t.hero.headlineLine2)}</span>
          </h1>

          <p className="landing-lead relative z-10 mt-5 w-full max-w-2xl px-2 text-[15px] leading-relaxed text-balance text-(--fg-muted) sm:mt-6 sm:text-[19px]">
            {hangEndPunctuation(glassCopy.heroLead)}
          </p>

          <div className="landing-slider relative z-10 mt-12 flex w-full justify-center">
            <div
              ref={sliderRef}
              data-sweep-keep=""
              className="-mx-20 -mt-8 -mb-28 box-content w-full max-w-sm rounded-[80px] px-20 pt-8 pb-28"
            >
              <GlassSlideToConfirm
                size="xl"
                fill={false}
                pendingLabel={glassCopy.slideSuccess}
                successLabel={glassCopy.slideSuccess}
                onConfirm={confirmUnlock}
              >
                {glassCopy.slidePrompt}
              </GlassSlideToConfirm>
            </div>
          </div>

          <div
            className="landing-details relative z-10 mt-10 flex flex-wrap items-center justify-center gap-x-6 gap-y-2 text-[13px] text-(--fg-muted)"
            onAnimationEnd={(event) => {
              if (event.target === event.currentTarget && event.animationName === "landing-rise") finishLandingEntrance();
            }}
          >
            <span>{t.hero.compatibility}</span>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1 font-medium text-(--fg) transition-opacity hover:opacity-75"
            >
              <span>{t.hero.primaryCta}</span>
              <ArrowDownRight aria-hidden="true" className="size-3.5" />
            </a>
          </div>
        </div>
      </section>
  );

  const studio = (
    <div className="bg-(--bg) text-(--fg)">
      {/* Chapter 2: Editorial Manifesto + Live Liquid Glass Acoustic Console */}
      <section id="studio" className="scroll-mt-14 border-b border-rail">
        <div className="glass-rail-shell grid lg:grid-cols-[minmax(0,5fr)_minmax(0,6fr)] lg:divide-x divide-rail">
          <RailRivet position="bottom-left" />
          <RailRivet position="bottom-right" />

          <div ref={observeEntrance} className="reading-passage flex flex-col justify-center gap-8 px-6 py-14 sm:px-10 sm:py-16 lg:px-12 xl:px-16 xl:py-20">
            <div>
              <div aria-hidden="true" className="reading-wave">
                <svg viewBox="0 0 190 36"><path id="reading-wave-bars" d={readingWave} /></svg>
                <div className="reading-wave-window">
                  <div className="reading-wave-fill"><svg viewBox="0 0 190 36"><use href="#reading-wave-bars" /></svg></div>
                </div>
              </div>

              <h2 className="glass-h2 text-(--fg)">{t.scrubLines[0]}</h2>

              <p className="mt-5 max-w-[48ch] text-base leading-relaxed text-(--fg-muted)">
                {t.scrubLines.slice(1).join(locale.startsWith("zh") || locale === "ja" ? "" : " ")}
              </p>
            </div>

            <div className="space-y-6">
              <div className="flex flex-wrap items-center gap-5">
                <a
                  href={APP_STORE_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="apple-press inline-flex h-11 items-center rounded-full bg-[#0071E3] px-6 text-[15px] font-medium text-white hover:bg-[#0077ED]"
                >
                  {t.hero.primaryCta}
                </a>
                <Link
                  to="/#privacy"
                  className="apple-press inline-flex h-11 items-center gap-1 text-[15px] font-medium text-(--accent) hover:underline hover:underline-offset-4"
                >
                  <span>{t.hero.secondaryCta}</span>
                  <ChevronRight aria-hidden="true" className="size-4" />
                </Link>
              </div>

              <dl className="grid grid-cols-3 gap-4 border-t border-rail pt-6">
                {glassCopy.metrics.map((item) => (
                  <div key={item.label} className="flex flex-col gap-1">
                    <dt className="text-[12px] leading-snug text-(--fg-muted)">{item.label}</dt>
                    <dd className="font-num order-first text-[26px] leading-none font-semibold tracking-[-0.03em] text-(--fg) sm:text-[32px]">
                      {item.value}
                    </dd>
                  </div>
                ))}
              </dl>
            </div>
          </div>

          <AcousticConsole t={t} />
        </div>
      </section>

      {/* Chapter 3: Single-Stage Interactive Acoustic Instrument Gallery */}
      <section id="highlights" aria-labelledby="highlights-heading" className="scroll-mt-16 border-b border-rail">
        <div className="glass-rail-shell px-4 py-16 sm:px-8 sm:py-20 lg:px-12">
          <RailRivet position="bottom-left" />
          <RailRivet position="bottom-right" />

          <div className="flex flex-col items-start justify-between gap-6 lg:flex-row lg:items-end">
            <div className="min-w-0 max-w-xl">
              <h2 id="highlights-heading" className="glass-h2 text-(--fg)">{t.highlights.title}</h2>
              <p className="mt-3 text-[15px] text-(--fg-muted) sm:text-[16px]">{glassCopy.galleryHint}</p>
            </div>

            <div className="max-w-full overflow-x-auto py-1 xl:overflow-visible">
              <GlassTabs
                aria-label={t.highlights.title}
                size="lg"
                value={activeInstrument}
                onValueChange={setActiveInstrument}
                options={instrumentOptions}
                className="max-sm:[&_button]:h-8 max-sm:[&_button]:px-2.5 max-sm:[&_button]:text-[12px]"
              />
            </div>
          </div>

          <div className="mt-8 sm:mt-10">
            {activeInstrument === "footprint" && <ListeningFootprintSlide t={t} locale={locale} />}

            {activeInstrument === "rhythm" && <CircadianDialSlide t={t} />}

            {activeInstrument === "persona" && <AcousticPersonaSlide copy={glassCopy} />}

            {activeInstrument === "gear" && (
              <article
                id="highlight-card-3"
                aria-labelledby="gear-comparison-heading"
                className="instrument-panel relative isolate overflow-hidden rounded-[28px] bg-(--surface) text-(--fg) ring-1 ring-black/[0.07] dark:ring-white/[0.1]"
              >
                <AcousticAtmosphere variant="light-gear" />
                <OpticalGrid cols={19} rows={11} cellSize={44} tone="auto" />

                <div className="instrument-copy relative z-10 w-full min-w-0 max-w-md">
                  <h3 id="gear-comparison-heading" className="text-[28px] leading-[1.12] font-semibold tracking-[-0.028em] sm:text-[38px]">
                    {t.highlights.gearTitle}
                  </h3>
                  <p className="mt-3.5 text-[15px] leading-relaxed text-(--fg-muted) sm:text-[16px]">{t.highlights.gearBody}</p>
                  <div className="mt-6 grid grid-cols-2 gap-2.5">
                    {GEAR_PROFILES.map((gear, idx) => {
                      const selected = idx === gearIdx;
                      return (
                        <button
                          key={gear.id}
                          type="button"
                          aria-pressed={selected}
                          aria-controls="gear-comparison-result"
                          onClick={() => setGearIdx(idx)}
                          className={`apple-press min-h-12 min-w-0 cursor-pointer rounded-2xl px-3.5 py-2.5 text-left text-[12px] font-medium focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0071E3] ${
                            selected
                              ? "bg-(--fg) text-(--bg) shadow-sm"
                              : "bg-(--surface-subtle) text-(--fg) ring-1 ring-black/[0.07] hover:bg-black/[0.06] dark:ring-white/[0.1] dark:hover:bg-white/[0.08]"
                          }`}
                        >
                          <span className="block truncate font-semibold">{gear.name.replace(" (USB-C)", "")}</span>
                          <span className="font-num mt-0.5 block text-[12px] opacity-75">
                            {(gear.sharePercent / 100).toLocaleString(locale, { style: "percent", maximumFractionDigits: 1 })}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="relative z-10 flex w-full min-w-0 flex-col items-center justify-center">
                  <div ref={observeEntrance} data-highlight-visual aria-hidden="true">
                    <GearArtwork gear={activeGear} className="size-40 sm:size-52" />
                  </div>
                  <GlassCard
                    id="gear-comparison-result"
                    aria-live="polite"
                    aria-atomic="true"
                    tint={0.78}
                    blur={4}
                    className="mt-4 w-full max-w-sm rounded-[24px] p-5"
                  >
                    <h4 className="text-center text-[16px] font-semibold text-(--fg)">{activeGear.name}</h4>
                    <dl className="mt-3.5 grid grid-cols-2 gap-x-4 gap-y-3 border-t border-black/10 pt-3.5 text-[12px] text-(--fg-muted) dark:border-white/10">
                      {gearSpecs.map(([label, value]) => (
                        <div key={label}>
                          <dt>{label}</dt>
                          <dd className="font-num mt-0.5 font-semibold text-(--fg)">{value}</dd>
                        </div>
                      ))}
                    </dl>
                  </GlassCard>
                </div>
              </article>
            )}

            {activeInstrument === "poster" && (
              <article
                id="highlight-card-4"
                className="instrument-panel relative isolate overflow-hidden rounded-[28px] bg-[#07090F] text-white ring-1 ring-white/[0.09]"
              >
                <div aria-hidden="true" className="pointer-events-none absolute inset-0 overflow-hidden select-none">
                  <span
                    className="absolute top-1/2 right-[8%] size-[460px] -translate-y-1/2 rounded-full"
                    style={{ background: `radial-gradient(circle, ${activePosterTheme.glow} 0%, transparent 70%)` }}
                  />
                </div>
                <OpticalGrid cols={19} rows={11} cellSize={44} tone="dark" className="opacity-65" />

                <div className="instrument-copy relative z-10 w-full min-w-0 max-w-md">
                  <h3 className="text-[28px] leading-[1.12] font-semibold tracking-[-0.028em] sm:text-[38px]">
                    {t.highlights.slide4Title1}<br />{t.highlights.slide4Title2}
                  </h3>
                  <p className="mt-3.5 text-[15px] leading-relaxed text-[#A1A1AA] sm:text-[16px]">{t.highlights.slide4Body}</p>
                  <div
                    className="mt-6 inline-flex max-w-full flex-wrap items-center gap-2 rounded-full border border-white/[0.12] bg-white/[0.06] px-3 py-2.5 backdrop-blur-md sm:gap-3 sm:px-4"
                    role="group"
                    aria-labelledby="poster-theme-label"
                  >
                    {POSTER_THEMES.map((themeItem, idx) => (
                      <button
                        key={themeItem.id}
                        type="button"
                        aria-label={t.highlights.themeNames[idx]}
                        aria-pressed={idx === posterThemeIdx}
                        aria-controls="poster-preview"
                        onClick={() => setPosterThemeIdx(idx)}
                        className={`apple-press relative size-7 cursor-pointer rounded-full before:absolute before:-inset-y-2 before:-inset-x-1 ${
                          idx === posterThemeIdx ? "scale-110 ring-2 ring-white ring-offset-2 ring-offset-[#141720]" : "opacity-80 ring-1 ring-white/25 hover:opacity-100"
                        }`}
                        style={{ backgroundColor: themeItem.swatch }}
                      />
                    ))}
                  </div>
                  <div id="poster-theme-label" className="mt-3 font-mono text-[12px] text-[#8E93A0]">
                    {t.highlights.currentTheme(t.highlights.themeNames[posterThemeIdx])}
                  </div>
                </div>

                <div className="relative z-10 flex w-full min-w-0 items-center justify-center">
                  <div
                    id="poster-preview"
                    ref={observeEntrance}
                    data-highlight-visual
                    className="w-full max-w-[300px] rounded-[26px] p-5 shadow-[0_28px_68px_rgba(0,0,0,0.6)] ring-1 ring-white/15"
                    style={{ background: activePosterTheme.bg, color: activePosterTheme.text }}
                  >
                    <div className="flex items-center justify-between text-[11px]">
                      <span className="font-semibold">{t.brand}</span>
                      <span className="font-num font-mono" style={{ color: activePosterTheme.muted }}>2024–2026</span>
                    </div>
                    <div className="mt-4 flex items-center gap-3.5">
                      <img src="/media/gear-max.png" alt="AirPods Max" className="size-16 object-contain" />
                      <div>
                        <div className="font-num text-[22px] leading-tight font-semibold tracking-tight">{t.highlights.posterTotal}</div>
                        <div className="mt-0.5 text-[11px]" style={{ color: activePosterTheme.muted }}>{t.highlights.posterTagline}</div>
                      </div>
                    </div>
                    <div className="mt-5 flex h-12 items-end gap-[4px]">
                      {posterMinutes.slice(4, 24).map((m, idx) => (
                        <span
                          key={idx}
                          className="flex-1 rounded-full"
                          style={{
                            height: `${Math.max(12, Math.round((m / posterMax) * 100))}%`,
                            backgroundColor: idx + 4 === 8 ? activePosterTheme.barActive : activePosterTheme.barIdle,
                          }}
                        />
                      ))}
                    </div>
                  </div>
                </div>
              </article>
            )}
          </div>
        </div>
      </section>

      {/* Chapter 4: Zero-Server Privacy Vault */}
      <section id="privacy" tabIndex={-1} aria-labelledby="privacy-heading" className="relative scroll-mt-16 overflow-hidden border-b border-rail bg-(--surface-subtle) text-(--fg) outline-none dark:bg-[#06080D]">
        <AcousticAtmosphere variant="dark-privacy" />
        <div className="glass-rail-shell px-5 py-24 sm:px-10 sm:py-32 lg:px-12">
          <RailRivet position="top-left" />
          <RailRivet position="top-right" />
          <RailRivet position="bottom-left" />
          <RailRivet position="bottom-right" />
          <OpticalGrid cols={21} rows={11} cellSize={44} tone="auto" className="opacity-70" />

          <div className="relative z-10 mx-auto max-w-2xl text-center">
            <GlassCard blur={4} className="mx-auto flex size-14 items-center justify-center rounded-2xl">
              <Lock className="size-6 text-[#0D9488] dark:text-[#5EEAD4]" />
            </GlassCard>
            <h2 id="privacy-heading" className="glass-h2 mt-6 text-(--fg)">
              {t.privacy.title1}<br />{t.privacy.title2}
            </h2>
            <p className="glass-lead mx-auto mt-4 max-w-xl text-(--fg-muted)">{t.privacy.subtitle}</p>
          </div>

          <PrivacyCardsGrid cards={t.privacy.cards} className="relative z-10 mt-14 sm:mt-16" valClassName="text-[36px] leading-none sm:text-[44px]" />

          <div className="relative z-10 mt-12 flex flex-col items-center justify-center gap-3 text-center">
            <Link
              to="/privacy"
              className="apple-press inline-flex h-11 items-center gap-1 rounded-full px-5 text-[15px] font-medium text-(--accent) hover:bg-black/[0.04] dark:hover:bg-white/[0.06]"
            >
              <span>{t.privacy.readFull}</span>
              <ChevronRight aria-hidden="true" className="size-4" />
            </Link>
            <span className="font-mono text-[12px] text-(--fg-subtle)">{t.privacy.updatedNote}</span>
          </div>
        </div>
      </section>

      {/* Chapter 5: Liquid Glass FAQ Tiles & Direct Contact */}
      <section id="support" className="scroll-mt-16 bg-(--bg)">
        <div className="glass-rail-shell px-5 py-20 sm:px-10 sm:py-28 lg:px-12">
          <div className="mx-auto max-w-[840px]">
            <h2 className="glass-h2 text-(--fg)">{t.support.title}</h2>
            <p className="mt-3 text-[15px] text-(--fg-muted) sm:text-[16px]">{t.support.subtitle}</p>
            <div className="mt-8"><FaqList items={t.support.faqs} /></div>
            <SupportContact labels={t.support} />
          </div>
        </div>
      </section>
    </div>
  );

  return (
    <>
      {landing}
      <Activity mode={isUnlocked ? "visible" : "hidden"}>{studio}</Activity>
    </>
  );
}
