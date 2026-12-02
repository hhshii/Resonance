import { FaqList } from "@/components/FaqList";
import { SupportContact } from "@/components/SupportContact";
import { useEffect, useState, type CSSProperties } from "react";
import { ChevronRight, Lock } from "lucide-react";
import { Link } from "react-router-dom";
import {
  GearArtwork,
  Reveal,
} from "@/components/AppleEffects";
import { CircadianDialSlide } from "@/components/CircadianDialSlide";
import { ListeningFootprintSlide } from "@/components/ListeningFootprintSlide";
import { ProductMarquee } from "@/components/ProductMarquee";
import { HighlightCarousel } from "@/components/HighlightCarousel";
import { observeEntrance } from "@/lib/observe-entrance";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import {
  APP_STORE_URL,
  GEAR_PROFILES,
  formatHourRange,
} from "@/lib/showcase-data";

const posterMinutes = GEAR_PROFILES[0].hourlyMinutes;
const posterMax = Math.max(1, ...posterMinutes);

const POSTER_THEMES = [
  {
    id: "obsidian",
    swatch: "#111827",
    bg: "linear-gradient(180deg, #111B2E 0%, #070C17 100%)",
    text: "#FFFFFF",
    muted: "rgba(255,255,255,0.58)",
    barActive: "#3B82F6",
    barIdle: "rgba(255,255,255,0.22)",
  },
  {
    id: "alabaster",
    swatch: "#F3F4F6",
    bg: "linear-gradient(180deg, #FFFFFF 0%, #F1F5F9 100%)",
    text: "#111827",
    muted: "rgba(17,24,39,0.52)",
    barActive: "#0071E3",
    barIdle: "rgba(17,24,39,0.14)",
  },
  {
    id: "cobalt",
    swatch: "#1242A8",
    bg: "linear-gradient(180deg, #1750C8 0%, #0A2569 100%)",
    text: "#FFFFFF",
    muted: "rgba(219,234,254,0.75)",
    barActive: "#93C5FD",
    barIdle: "rgba(255,255,255,0.24)",
  },
  {
    id: "terracotta",
    swatch: "#C0482A",
    bg: "linear-gradient(180deg, #BA4629 0%, #632112 100%)",
    text: "#FFFFFF",
    muted: "rgba(255,237,213,0.72)",
    barActive: "#FDE68A",
    barIdle: "rgba(255,255,255,0.24)",
  },
  {
    id: "titanium",
    swatch: "#525866",
    bg: "linear-gradient(180deg, #474D59 0%, #20242C 100%)",
    text: "#FFFFFF",
    muted: "rgba(228,228,231,0.7)",
    barActive: "#60A5FA",
    barIdle: "rgba(255,255,255,0.24)",
  },
] as const;

const readingWave = [
  2, 3, 5, 3, 8, 14, 7, 4, 11, 17, 10, 5, 3, 6, 12, 8, 4, 2, 5, 9, 15,
  11, 6, 3, 7, 12, 8, 5, 3, 6, 10, 7, 4, 2, 4, 6, 3, 2,
].map((height, i) => `M${i * 5 + 2} ${18 - height}v${height * 2}`).join(" ");

export function HomePage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];

  useEffect(() => {
    document.title = t.pageTitle;
  }, [t.pageTitle]);

  const [gearIdx, setGearIdx] = useState(0);
  const [posterThemeIdx, setPosterThemeIdx] = useState(0);

  const activeGear = GEAR_PROFILES[gearIdx];
  const peakHour = activeGear.hourlyMinutes.indexOf(Math.max(...activeGear.hourlyMinutes));
  const activePosterTheme = POSTER_THEMES[posterThemeIdx];

  return (
    <div className="bg-white text-[#1D1D1F]">
      {/* ====================================================================
          1. Product preview and acoustic field
         ==================================================================== */}
      <section className="product-opening relative bg-white pt-12 sm:pt-20">
        <div ref={observeEntrance} className="hero-intro mx-auto max-w-[980px] px-5 text-center sm:px-6">
          <p className="text-[17px] font-semibold tracking-[-0.01em] text-[#1D1D1F] sm:text-[21px]">
            {t.hero.productName}
          </p>

          <h1 className="apple-display mt-2 text-[#1D1D1F]">
            {t.hero.headlineLine1}
            <br className="sm:hidden" />
            {locale.startsWith("zh") || locale === "ja" ? "" : " "}
            {t.hero.headlineLine2}
          </h1>

          <p className="mx-auto mt-4 max-w-[620px] text-[17px] leading-[1.48] font-normal text-[#6E6E73] sm:mt-5 sm:text-[21px]">
            {t.hero.subtitle}
          </p>

          <div className="mt-7 flex flex-wrap items-center justify-center gap-4 sm:mt-8">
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
              className="apple-press inline-flex h-11 items-center gap-0.5 px-2 text-[15px] font-medium text-[#0071E3] hover:underline hover:underline-offset-4"
            >
              <span>{t.hero.secondaryCta}</span>
              <ChevronRight className="size-4" />
            </Link>
          </div>
          <p className="mt-3 text-[13px] text-[#6E6E73]">{t.hero.compatibility}</p>
        </div>

        <ProductMarquee t={t} />
      </section>

      {/* ====================================================================
          2. Listening history introduction
         ==================================================================== */}
      <section className="product-introduction relative bg-[#F5F5F7] py-20 sm:py-32">
        <div ref={observeEntrance} className="reading-passage relative mx-auto max-w-[820px] px-6 sm:px-8">
          <div aria-hidden="true" className="reading-wave">
            <svg viewBox="0 0 190 36">
              <path id="reading-wave-bars" d={readingWave} />
            </svg>
            <div className="reading-wave-window">
              <div className="reading-wave-fill">
                <svg viewBox="0 0 190 36"><use href="#reading-wave-bars" /></svg>
              </div>
            </div>
          </div>
          <div className="space-y-3 sm:space-y-4">
            {t.scrubLines.map((line, index) => (
              <div key={line} ref={observeEntrance} className="reading-line">
                <p
                  className="apple-scrub-copy text-[#1D1D1F]"
                  style={{ "--entry-delay": `${index * 30}ms` } as CSSProperties}
                >
                  {line}
                </p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ====================================================================
          3. APPLE HIGHLIGHTS HORIZONTAL SNAP GALLERY
         ==================================================================== */}
      <section id="highlights" aria-labelledby="highlights-heading" className="highlights-section scroll-mt-14 bg-[#F5F5F7] pt-6 pb-20 sm:pt-10 sm:pb-28">
        <div className="highlight-section-heading">
          <Reveal>
            <div className="flex flex-col justify-between gap-2 sm:flex-row sm:items-end">
              <h2 id="highlights-heading" className="apple-section-title text-[#1D1D1F]">{t.highlights.title}</h2>
              <p className="text-[14px] text-[#6E6E73] sm:text-[15px]">{t.highlights.hint}</p>
            </div>
          </Reveal>
        </div>

        <HighlightCarousel labels={t.highlights}>
          <ListeningFootprintSlide t={t} locale={locale} />

          <CircadianDialSlide t={t} />

          <article
            id="highlight-card-3"
            data-slide
            aria-labelledby="gear-comparison-heading"
            className="highlight-card bg-[#EBECEF] text-[#1D1D1F]"
          >
            <div className="max-w-sm">
              <h3 id="gear-comparison-heading" className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]">
                {t.highlights.gearTitle}
              </h3>
              <p className="mt-3 text-[14px] leading-relaxed text-[#515154] sm:text-[15px]">
                {t.highlights.gearBody}
              </p>

              <div className="mt-4 grid grid-cols-2 gap-2">
                {GEAR_PROFILES.map((gear, idx) => (
                  <button
                    key={gear.id}
                    type="button"
                    aria-pressed={idx === gearIdx}
                    aria-controls="gear-comparison-result"
                    onClick={() => setGearIdx(idx)}
                    className={`apple-press min-h-11 min-w-0 cursor-pointer rounded-2xl px-3 py-2 text-left text-[12px] font-medium focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0071E3] ${
                      idx === gearIdx ? "bg-[#1D1D1F] text-white" : "bg-white/80 hover:bg-white"
                    }`}
                  >
                    <span className="block">{gear.name.replace(" (USB-C)", "")}</span>
                    <span className="font-num mt-0.5 block text-[12px]">
                      {(gear.sharePercent / 100).toLocaleString(locale, { style: "percent", maximumFractionDigits: 1 })}
                    </span>
                  </button>
                ))}
              </div>
            </div>

            <div className="flex min-w-0 flex-1 flex-col items-center justify-center">
              <div ref={observeEntrance} data-highlight-visual aria-hidden="true">
                <GearArtwork gear={activeGear} className="highlight-gear-art size-32 sm:size-44" />
              </div>
              <div id="gear-comparison-result" aria-live="polite" aria-atomic="true" className="mt-2 w-full max-w-sm">
                <h4 className="text-center text-[16px] font-semibold">{activeGear.name}</h4>
                <dl className="mt-3 grid grid-cols-2 gap-x-3 gap-y-2.5 border-t border-black/10 pt-3 text-[12px] text-[#515154]">
                  <div>
                    <dt>{t.hero.mock.totalLabel}</dt>
                    <dd className="font-num font-semibold text-[#1D1D1F]">{t.formatMinutes(activeGear.totalMinutes)}</dd>
                  </div>
                  <div>
                    <dt>{t.highlights.gearPeakLabel}</dt>
                    <dd className="font-num font-semibold text-[#1D1D1F]">{formatHourRange(peakHour)}</dd>
                  </div>
                  <div>
                    <dt>{t.highlights.gearLevelLabel}</dt>
                    <dd className="font-num font-semibold text-[#1D1D1F]">{activeGear.leqDb} dB(A)</dd>
                  </div>
                  <div>
                    <dt>{t.highlights.gearSpanLabel}</dt>
                    <dd className="font-num font-semibold text-[#1D1D1F]">
                      {activeGear.spanDays.toLocaleString(locale, { style: "unit", unit: "day", unitDisplay: "short" })}
                    </dd>
                  </div>
                </dl>
              </div>
            </div>
          </article>

          {/* SLIDE 4 — Interactive Acoustic Poster Studio */}
          <article
            id="highlight-card-4"
            data-slide
            className="highlight-card bg-[#0B0C10] text-white"
          >
            <div className="max-w-sm">
              <h3 className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]">
                {t.highlights.slide4Title1}
                <br />
                {t.highlights.slide4Title2}
              </h3>
              <p className="mt-3 text-[14px] leading-relaxed text-[#A1A1A6] sm:text-[15px]">
                {t.highlights.slide4Body}
              </p>

              <div className="mt-5 flex items-center gap-3" role="group" aria-labelledby="poster-theme-label">
                {POSTER_THEMES.map((themeItem, idx) => {
                  const active = idx === posterThemeIdx;
                  const label = t.highlights.themeNames[idx];
                  return (
                    <button
                      key={themeItem.id}
                      type="button"
                      aria-label={label}
                      aria-pressed={active}
                      aria-controls="poster-preview"
                      onClick={() => setPosterThemeIdx(idx)}
                      className={`apple-press relative size-7 rounded-full before:absolute before:-inset-y-2 before:-inset-x-1 ${
                        active
                          ? "scale-110 ring-2 ring-white ring-offset-2 ring-offset-[#0B0C10]"
                          : "opacity-80 ring-1 ring-white/25 hover:opacity-100"
                      }`}
                      style={{ backgroundColor: themeItem.swatch }}
                    />
                  );
                })}
              </div>
              <div id="poster-theme-label" className="mt-2.5 text-[12px] text-[#86868B]">
                {t.highlights.currentTheme(t.highlights.themeNames[posterThemeIdx])}
              </div>
            </div>

            <div className="flex flex-1 items-center justify-center md:flex-none">
              <div
                id="poster-preview"
                ref={observeEntrance}
                data-highlight-visual
                className="highlight-poster w-full max-w-[288px] rounded-[22px] p-5 shadow-[0_24px_60px_rgba(0,0,0,0.5)]"
                style={{ background: activePosterTheme.bg, color: activePosterTheme.text }}
              >
                <div className="flex items-center justify-between text-[11px]">
                  <span className="font-semibold">{t.brand}</span>
                  <span className="font-num" style={{ color: activePosterTheme.muted }}>
                    2024–2026
                  </span>
                </div>
                <div className="mt-4 flex items-center gap-3.5">
                  <img
                    src="/media/gear-max.png"
                    alt="AirPods Max"
                    className="highlight-poster-gear size-16 object-contain"
                  />
                  <div>
                    <div className="font-num text-[21px] leading-tight font-semibold tracking-tight">
                      {t.highlights.posterTotal}
                    </div>
                    <div className="mt-0.5 text-[11px]" style={{ color: activePosterTheme.muted }}>
                      {t.highlights.posterTagline}
                    </div>
                  </div>
                </div>
                <div className="highlight-poster-bars mt-5 flex h-12 items-end gap-[4px]">
                  {posterMinutes.slice(4, 24).map((m, idx) => (
                    <span
                      key={idx}
                      className="flex-1 rounded-full"
                      style={{
                        height: `${Math.max(12, Math.round((m / posterMax) * 100))}%`,
                        backgroundColor:
                          idx + 4 === 8
                            ? activePosterTheme.barActive
                            : activePosterTheme.barIdle,
                      }}
                    />
                  ))}
                </div>
              </div>
            </div>
          </article>
        </HighlightCarousel>
      </section>

      {/* ====================================================================
          5. PRIVACY SUMMARY
         ==================================================================== */}
      <section id="privacy" tabIndex={-1} aria-labelledby="privacy-heading" className="scroll-mt-12 bg-black py-24 text-[#F5F5F7] outline-none sm:py-36">
        <div className="mx-auto max-w-[980px] px-5 sm:px-6">
          <Reveal>
            <div className="mx-auto max-w-2xl text-center">
              <div className="mx-auto flex size-14 items-center justify-center rounded-2xl bg-[#161617] ring-1 ring-white/[0.1]">
                <Lock className="size-6 text-[#5EEAD4]" />
              </div>

              <h2 id="privacy-heading" className="apple-section-title mt-6 text-white">
                {t.privacy.title1}
                <br />
                {t.privacy.title2}
              </h2>

              <p className="mx-auto mt-4 max-w-xl text-[16px] leading-relaxed text-[#A1A1A6] sm:text-[18px]">
                {t.privacy.subtitle}
              </p>
            </div>
          </Reveal>

          <div className="mt-14 grid grid-cols-2 gap-3 sm:mt-16 sm:gap-4 lg:grid-cols-4">
            {t.privacy.cards.map((item, idx) => (
              <Reveal key={item.title} order={idx}>
                <div className="h-full rounded-[22px] bg-[#161617] p-5 ring-1 ring-white/[0.08] sm:p-6">
                  <div className="font-num text-[24px] font-semibold tracking-tight text-white sm:text-[30px]">
                    {item.val}
                  </div>
                  <div className="mt-2 text-[14px] font-medium text-[#F5F5F7]">{item.title}</div>
                  <p className="mt-1.5 text-[13px] leading-relaxed text-[#86868B]">{item.desc}</p>
                </div>
              </Reveal>
            ))}
          </div>

          <Reveal>
            <div className="mt-10 flex flex-col items-center justify-center gap-3 text-center">
              <div className="flex flex-wrap items-center justify-center gap-3">
                <Link
                  to="/privacy"
                  className="apple-press inline-flex h-11 items-center gap-0.5 px-3 text-[14px] font-medium text-[#2997FF] hover:underline hover:underline-offset-4"
                >
                  <span>{t.privacy.readFull}</span>
                  <ChevronRight className="size-4" />
                </Link>
              </div>
              <span className="text-[12px] text-[#86868B]">{t.privacy.updatedNote}</span>
            </div>
          </Reveal>
        </div>
      </section>

      {/* ====================================================================
          6. SUPPORT & FAQ SUMMARY
         ==================================================================== */}
      <section id="support" className="scroll-mt-12 bg-[#F5F5F7] pt-20 pb-8 sm:pt-28 sm:pb-12">
        <div className="mx-auto max-w-[820px] px-5 sm:px-6">
          <Reveal>
            <h2 className="apple-section-title text-[#1D1D1F]">{t.support.title}</h2>
            <p className="mt-2.5 text-[15px] text-[#6E6E73]">{t.support.subtitle}</p>
          </Reveal>

          <div className="mt-10">
            <FaqList items={t.support.faqs} revealOnScroll />
          </div>

          <SupportContact labels={t.support} />
        </div>
      </section>
    </div>
  );
}
