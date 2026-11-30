import { useEffect, useMemo, useRef, useState } from "react";
import {
  Check,
  ChevronLeft,
  ChevronRight,
  Copy,
  Lock,
  Mail,
  Plus,
  X,
} from "lucide-react";
import { Link } from "react-router-dom";
import {
  AcousticHeatmapPreview,
  AnimatedNumber,
  LivePhonePreview,
  Reveal,
  SpecularCard,
  StickyHardwareChapter,
  usePrefersReducedMotion,
} from "@/components/AppleEffects";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import {
  APP_STORE_URL,
  CONTACT_EMAIL,
  formatHourRange,
  GEAR_PROFILES,
} from "@/lib/showcase-data";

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

export function HomePage({ locale }: { locale: LocaleCode }) {
  const reducedMotion = usePrefersReducedMotion();
  const t = STRINGS[locale];

  useEffect(() => {
    document.title = t.pageTitle;
  }, [t.pageTitle]);

  // Continuous scroll-linked effects (rAF throttled, compositor transforms only)
  const [heroProgress, setHeroProgress] = useState(0);
  const [scrubProgress, setScrubProgress] = useState(0);

  const heroStageRef = useRef<HTMLDivElement | null>(null);
  const scrubSectionRef = useRef<HTMLElement | null>(null);
  const carouselRef = useRef<HTMLDivElement | null>(null);

  const [activeSlide, setActiveSlide] = useState(0);
  const [dialHour, setDialHour] = useState(8);
  const [gearIdx, setGearIdx] = useState(0);
  const [posterThemeIdx, setPosterThemeIdx] = useState(0);
  const [privacySheetOpen, setPrivacySheetOpen] = useState(false);
  const [openFaq, setOpenFaq] = useState<string>("no-data");
  const [copiedEmail, setCopiedEmail] = useState(false);

  const activeGear = GEAR_PROFILES[gearIdx];
  const activePosterTheme = POSTER_THEMES[posterThemeIdx];
  const dialGear = GEAR_PROFILES[0];
  const dialMax = useMemo(() => Math.max(1, ...dialGear.hourlyMinutes), [dialGear]);
  const dialTotal = useMemo(
    () => Math.max(1, dialGear.hourlyMinutes.reduce((a, b) => a + b, 0)),
    [dialGear],
  );
  const dialMins = dialGear.hourlyMinutes[dialHour] ?? 0;

  useEffect(() => {
    let rafId = 0;
    const update = () => {
      rafId = 0;
      if (!reducedMotion && heroStageRef.current) {
        const rect = heroStageRef.current.getBoundingClientRect();
        const vh = window.innerHeight || 800;
        const p = Math.min(1, Math.max(0, (vh * 0.52 - rect.top) / (vh * 0.78)));
        setHeroProgress(p);
      }
      if (scrubSectionRef.current) {
        const rect = scrubSectionRef.current.getBoundingClientRect();
        const vh = window.innerHeight || 800;
        const raw = (vh * 0.78 - rect.top) / (rect.height + vh * 0.22);
        setScrubProgress(Math.min(1, Math.max(0, raw)));
      }
    };

    const onScroll = () => {
      if (!rafId) rafId = requestAnimationFrame(update);
    };

    update();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", onScroll, { passive: true });
    return () => {
      if (rafId) cancelAnimationFrame(rafId);
      window.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", onScroll);
    };
  }, [reducedMotion]);

  useEffect(() => {
    if (!privacySheetOpen) return;
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setPrivacySheetOpen(false);
    };
    window.addEventListener("keydown", onKey);
    return () => {
      document.body.style.overflow = prevOverflow;
      window.removeEventListener("keydown", onKey);
    };
  }, [privacySheetOpen]);

  const handleCarouselScroll = () => {
    const el = carouselRef.current;
    if (!el) return;
    const cards = [...el.querySelectorAll<HTMLElement>("[data-slide]")];
    const center = el.scrollLeft + el.clientWidth / 2;
    let closest = 0;
    let minDist = Infinity;
    cards.forEach((card, idx) => {
      const cardCenter = card.offsetLeft + card.clientWidth / 2;
      const dist = Math.abs(cardCenter - center);
      if (dist < minDist) {
        minDist = dist;
        closest = idx;
      }
    });
    setActiveSlide(closest);
  };

  const scrollToSlide = (idx: number) => {
    const el = carouselRef.current;
    if (!el) return;
    const target = el.querySelectorAll<HTMLElement>("[data-slide]")[idx];
    if (!target) return;
    target.scrollIntoView({
      behavior: reducedMotion ? "auto" : "smooth",
      inline: "center",
      block: "nearest",
    });
    setActiveSlide(idx);
  };

  const handleCopyEmail = () => {
    navigator.clipboard?.writeText(CONTACT_EMAIL).catch(() => {});
    setCopiedEmail(true);
    window.setTimeout(() => setCopiedEmail(false), 1800);
  };

  // Scroll-driven physical hero transforms
  const phoneScale = reducedMotion ? 1 : 1 + heroProgress * 0.05;
  const phoneShiftY = reducedMotion ? 0 : heroProgress * -16;
  const ringExpand = reducedMotion ? 1 : 1 + heroProgress * 0.14;
  const leftGearY = reducedMotion ? 0 : heroProgress * -48;
  const leftGearX = reducedMotion ? 0 : heroProgress * -16;
  const leftGearRot = reducedMotion ? -7 : -7 - heroProgress * 6;
  const rightGearY = reducedMotion ? 0 : heroProgress * -62;
  const rightGearX = reducedMotion ? 0 : heroProgress * 16;
  const rightGearRot = reducedMotion ? 7 : 7 + heroProgress * 6;

  return (
    <div className="bg-white text-[#1D1D1F]">
      {/* ====================================================================
          1. HERO — OPTICAL TYPOGRAPHY + SCROLL-EXPANDING ACOUSTIC FIELD & PARALLAX
         ==================================================================== */}
      <section className="relative overflow-hidden bg-white pt-12 pb-16 sm:pt-20 sm:pb-28">
        <div className="mx-auto max-w-[980px] px-5 text-center sm:px-6">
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
            <a
              href="#privacy"
              className="apple-press inline-flex h-11 items-center gap-0.5 px-2 text-[15px] font-medium text-[#0071E3] hover:underline hover:underline-offset-4"
            >
              <span>{t.hero.secondaryCta}</span>
              <ChevronRight className="size-4" />
            </a>
          </div>
        </div>

        {/* Scroll-Linked Acoustic Field & Hardware Depth Stage */}
        <div
          ref={heroStageRef}
          className="relative mx-auto mt-12 flex max-w-[1080px] items-center justify-center px-4 sm:mt-16"
        >
          {/* Scroll-Expanding Concentric Acoustic Wave Rings */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute top-1/2 left-1/2 h-[420px] w-[420px] will-change-transform sm:h-[640px] sm:w-[640px]"
            style={{
              transform: `translate3d(-50%, -50%, 0) scale(${ringExpand})`,
            }}
          >
            <svg viewBox="0 0 640 640" className="size-full" fill="none">
              <defs>
                <radialGradient id="heroAcousticGlow" cx="50%" cy="50%" r="50%">
                  <stop offset="0%" stopColor="#0071E3" stopOpacity="0.11" />
                  <stop offset="58%" stopColor="#0071E3" stopOpacity="0.02" />
                  <stop offset="100%" stopColor="#FFFFFF" stopOpacity="0" />
                </radialGradient>
              </defs>
              <circle cx="320" cy="320" r="310" fill="url(#heroAcousticGlow)" />
              {[158, 214, 272].map((r, i) => (
                <circle
                  key={r}
                  cx="320"
                  cy="320"
                  r={r}
                  stroke="#0071E3"
                  strokeWidth="1"
                  className="apple-ring-pulse"
                  style={
                    {
                      "--ring-min": (0.14 - i * 0.035).toFixed(3),
                      "--ring-max": (0.28 - i * 0.06).toFixed(3),
                      "--ring-dur": `${5.8 + i * 0.9}s`,
                      "--ring-delay": `${i * 0.45}s`,
                    } as React.CSSProperties
                  }
                />
              ))}
            </svg>
          </div>

          {/* Left Parallax Transparent Headphone (also peeks cleanly on mobile!) */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -left-8 w-[112px] opacity-85 will-change-transform sm:left-2 sm:w-[170px] sm:opacity-100 lg:left-8 lg:w-[235px]"
            style={{
              transform: `translate3d(${leftGearX}px, ${leftGearY}px, 0) rotate(${leftGearRot}deg)`,
            }}
          >
            <img
              src="/media/gear-max.png"
              alt=""
              className="w-full object-contain drop-shadow-[0_28px_36px_rgba(0,0,0,0.14)]"
            />
          </div>

          {/* Center Interactive Compact iPhone Stage (no tall screenshot overflow) */}
          <div
            className="relative z-10 will-change-transform"
            style={{
              transform: `translate3d(0, ${phoneShiftY}px, 0) scale(${phoneScale})`,
            }}
          >
            <LivePhonePreview t={t} />
          </div>

          {/* Right Parallax Transparent Headphone (also peeks cleanly on mobile!) */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -right-7 w-[98px] opacity-85 will-change-transform sm:right-3 sm:w-[152px] sm:opacity-100 lg:right-12 lg:w-[200px]"
            style={{
              transform: `translate3d(${rightGearX}px, ${rightGearY}px, 0) rotate(${rightGearRot}deg)`,
            }}
          >
            <img
              src="/media/gear-pro2.png"
              alt=""
              className="w-full object-contain drop-shadow-[0_24px_32px_rgba(0,0,0,0.14)]"
            />
          </div>
        </div>
      </section>

      {/* ====================================================================
          2. SCROLL-SCRUBBED READING HIGHLIGHT (with subtle Y-lift & waveform cursor)
         ==================================================================== */}
      <section ref={scrubSectionRef} className="bg-[#F5F5F7] py-20 sm:py-32">
        <div className="mx-auto max-w-[820px] px-6 sm:px-8">
          <div className="space-y-3 sm:space-y-4">
            {t.scrubLines.map((line, idx) => {
              const start = idx / t.scrubLines.length;
              const end = (idx + 1) / t.scrubLines.length;
              const local = reducedMotion
                ? 1
                : Math.min(1, Math.max(0, (scrubProgress - start * 0.82) / (end - start * 0.68)));
              const opacity = 0.2 + local * 0.8;
              const lift = reducedMotion ? 0 : (1 - local) * 6;

              return (
                <p
                  key={line}
                  className="apple-scrub-copy text-[#1D1D1F] will-change-transform"
                  style={{
                    opacity,
                    transform: `translate3d(0, ${lift}px, 0)`,
                  }}
                >
                  {line}
                </p>
              );
            })}
          </div>
        </div>
      </section>

      {/* ====================================================================
          3. APPLE HIGHLIGHTS HORIZONTAL SNAP GALLERY
         ==================================================================== */}
      <section id="highlights" className="scroll-mt-14 bg-[#F5F5F7] pt-6 pb-20 sm:pt-10 sm:pb-28">
        <div className="mx-auto max-w-[1024px] px-5 sm:px-6">
          <Reveal>
            <div className="flex flex-col justify-between gap-2 sm:flex-row sm:items-end">
              <h2 className="apple-section-title text-[#1D1D1F]">{t.highlights.title}</h2>
              <p className="text-[14px] text-[#6E6E73] sm:text-[15px]">{t.highlights.hint}</p>
            </div>
          </Reveal>
        </div>

        <div
          ref={carouselRef}
          onScroll={handleCarouselScroll}
          className="apple-carousel mt-8 flex snap-x snap-mandatory gap-4 overflow-x-auto px-5 pb-4 sm:mt-10 sm:gap-6 sm:px-[max(24px,calc((100vw-1024px)/2+24px))]"
        >
          {/* SLIDE 1 — Animated Tabular Stats + Annual Heatmap */}
          <article
            data-slide
            className="flex w-[88vw] max-w-[820px] shrink-0 snap-center flex-col gap-6 overflow-hidden rounded-[28px] bg-[#071530] p-6 text-white sm:p-10 md:flex-row md:items-center md:justify-between md:gap-10"
          >
            <div className="max-w-sm">
              <h3 className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]">
                {t.highlights.slide1Title1}
                <br />
                {t.highlights.slide1Title2}
              </h3>
              <p className="mt-3 text-[14px] leading-relaxed text-[#BFD3F8] sm:text-[15px]">
                {t.highlights.slide1Body}
              </p>
              <div className="mt-5 grid grid-cols-2 gap-4 border-t border-white/[0.12] pt-4">
                <div>
                  <div className="text-[24px] font-semibold tracking-tight">
                    <AnimatedNumber target={861} suffix={t.highlights.slide1Stat1Suffix} />
                  </div>
                  <div className="text-[12px] text-[#9BB7EB]">{t.highlights.slide1Stat1Label}</div>
                </div>
                <div>
                  <div className="text-[24px] font-semibold tracking-tight text-[#5EEAD4]">
                    <AnimatedNumber target={95} suffix="%" />
                  </div>
                  <div className="text-[12px] text-[#9BB7EB]">{t.highlights.slide1Stat2Label}</div>
                </div>
              </div>
            </div>

            <div className="flex flex-1 items-center justify-center md:flex-none">
              <AcousticHeatmapPreview t={t} />
            </div>
          </article>

          {/* SLIDE 2 — Interactive 360° Circadian Dial */}
          <article
            data-slide
            className="flex w-[88vw] max-w-[820px] shrink-0 snap-center flex-col gap-6 overflow-hidden rounded-[28px] bg-white p-6 text-[#1D1D1F] sm:p-10 md:flex-row md:items-center md:justify-between md:gap-10"
          >
            <div className="max-w-sm">
              <h3 className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]">
                {t.highlights.slide2Title1}
                <br />
                {t.highlights.slide2Title2}
              </h3>
              <p className="mt-3 text-[14px] leading-relaxed text-[#6E6E73] sm:text-[15px]">
                {t.highlights.slide2Body}
              </p>
              <div className="mt-5 flex flex-wrap gap-1.5">
                {t.highlights.slide2Presets.map((preset) => (
                  <button
                    key={preset.h}
                    type="button"
                    onClick={() => setDialHour(preset.h)}
                    className={`apple-press rounded-full px-3.5 py-1.5 text-[12px] font-medium ${
                      dialHour === preset.h
                        ? "bg-[#1D1D1F] text-white"
                        : "bg-[#F5F5F7] text-[#1D1D1F] hover:bg-[#E8E8ED]"
                    }`}
                  >
                    {preset.label}
                  </button>
                ))}
              </div>
            </div>

            <div className="flex flex-1 items-center justify-center md:flex-none">
              <div className="relative flex size-[240px] items-center justify-center sm:size-[284px]">
                <svg viewBox="0 0 320 320" className="size-full overflow-visible">
                  <circle
                    cx="160"
                    cy="160"
                    r="86"
                    fill="none"
                    stroke="#E5E5EA"
                    strokeDasharray="2 4"
                    strokeWidth="1"
                  />
                  {[
                    { text: "00", x: 160, y: 18 },
                    { text: "06", x: 304, y: 164 },
                    { text: "12", x: 160, y: 310 },
                    { text: "18", x: 16, y: 164 },
                  ].map((m) => (
                    <text
                      key={m.text}
                      x={m.x}
                      y={m.y}
                      textAnchor="middle"
                      className="fill-[#86868B] font-mono text-[11px]"
                    >
                      {m.text}
                    </text>
                  ))}
                  {dialGear.hourlyMinutes.map((mins, h) => {
                    const rad = ((h * 15 - 90) * Math.PI) / 180;
                    const ratio = mins / dialMax;
                    const innerR = 88;
                    const outerR = innerR + (mins === 0 ? 6 : 12 + ratio * 38);
                    const isSel = h === dialHour;
                    return (
                      <g
                        key={h}
                        className="cursor-pointer"
                        onMouseEnter={() => setDialHour(h)}
                        onClick={() => setDialHour(h)}
                      >
                        <line
                          x1={160 + Math.cos(rad) * innerR}
                          y1={160 + Math.sin(rad) * innerR}
                          x2={160 + Math.cos(rad) * 140}
                          y2={160 + Math.sin(rad) * 140}
                          stroke="transparent"
                          strokeWidth="16"
                        />
                        <line
                          x1={160 + Math.cos(rad) * innerR}
                          y1={160 + Math.sin(rad) * innerR}
                          x2={160 + Math.cos(rad) * outerR}
                          y2={160 + Math.sin(rad) * outerR}
                          stroke={
                            isSel
                              ? "#0071E3"
                              : mins === 0
                                ? "#E5E5EA"
                                : `rgba(0, 113, 227, ${(0.22 + ratio * 0.65).toFixed(2)})`
                          }
                          strokeWidth={isSel ? 7.5 : 5.5}
                          strokeLinecap="round"
                        />
                        {isSel ? (
                          <circle
                            cx={160 + Math.cos(rad) * 76}
                            cy={160 + Math.sin(rad) * 76}
                            r="4"
                            fill="#F97316"
                          />
                        ) : null}
                      </g>
                    );
                  })}
                </svg>

                <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center">
                  <span className="font-mono text-[11px] font-medium text-[#0071E3]">
                    {formatHourRange(dialHour)}
                  </span>
                  <span className="font-num mt-0.5 text-[22px] font-semibold tracking-tight text-[#1D1D1F]">
                    {dialMins > 0 ? t.formatMinutes(dialMins) : t.highlights.noData}
                  </span>
                  <span className="font-num mt-0.5 text-[11px] text-[#6E6E73]">
                    {t.highlights.ofDay(((dialMins / dialTotal) * 100).toFixed(1))}
                  </span>
                </div>
              </div>
            </div>
          </article>

          {/* SLIDE 3 — 80+ Transparent Hardware Catalog */}
          <article
            data-slide
            className="flex w-[88vw] max-w-[820px] shrink-0 snap-center flex-col gap-6 overflow-hidden rounded-[28px] bg-[#EBECEF] p-6 text-[#1D1D1F] sm:p-10 md:flex-row md:items-center md:justify-between md:gap-10"
          >
            <div className="max-w-sm">
              <h3 className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]">
                {t.highlights.slide3Title1}
                <br />
                {t.highlights.slide3Title2}
              </h3>
              <p className="mt-3 text-[14px] leading-relaxed text-[#515154] sm:text-[15px]">
                {t.highlights.slide3Body}
              </p>

              <div className="mt-4 grid grid-cols-2 gap-2">
                {GEAR_PROFILES.map((g, idx) => {
                  const active = idx === gearIdx;
                  return (
                    <button
                      key={g.id}
                      type="button"
                      onClick={() => setGearIdx(idx)}
                      className={`apple-press rounded-2xl px-3 py-2 text-left text-[12px] font-medium ${
                        active
                          ? "bg-[#1D1D1F] text-white"
                          : "bg-white/80 text-[#1D1D1F] hover:bg-white"
                      }`}
                    >
                      <div className="truncate">{g.name.replace(" (USB-C)", "")}</div>
                      <div
                        className={`font-num mt-0.5 text-[11px] ${
                          active ? "text-white/70" : "text-[#6E6E73]"
                        }`}
                      >
                        {t.highlights.shareShort(g.sharePercent, g.leqDb)}
                      </div>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="flex flex-1 flex-col items-center justify-center">
              <div className="flex size-[164px] items-center justify-center sm:size-[228px]">
                <img
                  key={activeGear.id}
                  src={activeGear.image}
                  alt={activeGear.name}
                  className="apple-morph-in size-full object-contain drop-shadow-[0_24px_30px_rgba(0,0,0,0.16)]"
                />
              </div>
              <div className="mt-2 text-center">
                <div className="text-[16px] font-semibold text-[#1D1D1F]">{activeGear.name}</div>
                <div className="font-num mt-0.5 text-[12px] text-[#6E6E73]">
                  {t.highlights.gearFooter(
                    t.formatGearHours(activeGear.totalHoursZh, activeGear.totalHoursEn),
                    activeGear.spanDays,
                  )}
                </div>
              </div>
            </div>
          </article>

          {/* SLIDE 4 — Interactive Acoustic Poster Studio */}
          <article
            data-slide
            className="flex w-[88vw] max-w-[820px] shrink-0 snap-center flex-col gap-6 overflow-hidden rounded-[28px] bg-[#0B0C10] p-6 text-white sm:p-10 md:flex-row md:items-center md:justify-between md:gap-10"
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

              <div className="mt-5 flex items-center gap-3">
                {POSTER_THEMES.map((themeItem, idx) => {
                  const active = idx === posterThemeIdx;
                  const label = t.highlights.themeNames[idx];
                  return (
                    <button
                      key={themeItem.id}
                      type="button"
                      aria-label={label}
                      onClick={() => setPosterThemeIdx(idx)}
                      className={`apple-press size-7 rounded-full transition-transform ${
                        active
                          ? "scale-110 ring-2 ring-white ring-offset-2 ring-offset-[#0B0C10]"
                          : "opacity-80 ring-1 ring-white/25 hover:opacity-100"
                      }`}
                      style={{ backgroundColor: themeItem.swatch }}
                    />
                  );
                })}
              </div>
              <div className="mt-2.5 text-[12px] text-[#86868B]">
                {t.highlights.currentTheme(t.highlights.themeNames[posterThemeIdx])}
              </div>
            </div>

            <div className="flex flex-1 items-center justify-center md:flex-none">
              <div
                className="w-full max-w-[288px] rounded-[22px] p-5 shadow-[0_24px_60px_rgba(0,0,0,0.5)] transition-[background] duration-300"
                style={{
                  background: activePosterTheme.bg,
                  color: activePosterTheme.text,
                }}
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
                    className="size-16 object-contain"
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
                <div className="mt-5 flex h-12 items-end gap-[4px]">
                  {dialGear.hourlyMinutes.slice(4, 24).map((m, idx) => (
                    <span
                      key={idx}
                      className="flex-1 rounded-full"
                      style={{
                        height: `${Math.max(12, Math.round((m / dialMax) * 100))}%`,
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
        </div>

        {/* Apple Floating Pill Carousel Controls */}
        <div className="mt-6 flex items-center justify-center gap-3">
          <button
            type="button"
            aria-label={t.highlights.prevAria}
            onClick={() => scrollToSlide(Math.max(0, activeSlide - 1))}
            disabled={activeSlide === 0}
            className="apple-press flex size-9 items-center justify-center rounded-full bg-[#E8E8ED] text-[#1D1D1F] disabled:opacity-35"
          >
            <ChevronLeft className="size-4" />
          </button>

          <div className="flex h-9 items-center gap-2 rounded-full bg-[#E8E8ED] px-4">
            {[0, 1, 2, 3].map((idx) => (
              <button
                key={idx}
                type="button"
                aria-label={t.highlights.slideAria(idx + 1)}
                onClick={() => scrollToSlide(idx)}
                className={`h-2 rounded-full transition-all duration-300 ${
                  activeSlide === idx
                    ? "w-6 bg-[#1D1D1F]"
                    : "w-2 bg-[#1D1D1F]/30 hover:bg-[#1D1D1F]/55"
                }`}
              />
            ))}
          </div>

          <button
            type="button"
            aria-label={t.highlights.nextAria}
            onClick={() => scrollToSlide(Math.min(3, activeSlide + 1))}
            disabled={activeSlide === 3}
            className="apple-press flex size-9 items-center justify-center rounded-full bg-[#E8E8ED] text-[#1D1D1F] disabled:opacity-35"
          >
            <ChevronRight className="size-4" />
          </button>
        </div>
      </section>

      {/* ====================================================================
          4. STICKY SCROLL-TOLD HARDWARE CHAPTER (Blur-Bridged Morphing Stage)
         ==================================================================== */}
      <StickyHardwareChapter t={t} />

      {/* ====================================================================
          5. DARK PRIVACY CHAPTER (Pure Black + Pointer Specular Glass Cards)
         ==================================================================== */}
      <section id="privacy" className="scroll-mt-12 bg-black py-24 text-[#F5F5F7] sm:py-36">
        <div className="mx-auto max-w-[980px] px-5 sm:px-6">
          <Reveal>
            <div className="mx-auto max-w-2xl text-center">
              <div className="mx-auto flex size-14 items-center justify-center rounded-2xl bg-[#161617] ring-1 ring-white/[0.1]">
                <Lock className="size-6 text-[#5EEAD4]" />
              </div>

              <h2 className="apple-section-title mt-6 text-white">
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
              <Reveal key={item.title} delayMs={idx * 65}>
                <SpecularCard className="h-full rounded-[22px] bg-[#161617] p-5 ring-1 ring-white/[0.08] sm:p-6">
                  <div className="font-num text-[24px] font-semibold tracking-tight text-white sm:text-[30px]">
                    {item.val}
                  </div>
                  <div className="mt-2 text-[14px] font-medium text-[#F5F5F7]">{item.title}</div>
                  <p className="mt-1.5 text-[13px] leading-relaxed text-[#86868B]">{item.desc}</p>
                </SpecularCard>
              </Reveal>
            ))}
          </div>

          <Reveal delayMs={180}>
            <div className="mt-10 flex flex-col items-center justify-center gap-3 text-center">
              <div className="flex flex-wrap items-center justify-center gap-3">
                <button
                  type="button"
                  onClick={() => setPrivacySheetOpen(true)}
                  className="apple-press inline-flex h-11 items-center gap-1.5 rounded-full bg-white/[0.12] px-6 text-[14px] font-medium text-white ring-1 ring-white/[0.14] hover:bg-white/[0.18]"
                >
                  <span>{t.privacy.readFull}</span>
                  <ChevronRight className="size-4" />
                </button>
                <Link
                  to="/privacy"
                  className="apple-press inline-flex h-11 items-center gap-0.5 px-3 text-[14px] font-medium text-[#2997FF] hover:underline hover:underline-offset-4"
                >
                  <span>{t.privacy.openStandalone}</span>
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

          <div className="mt-10 divide-y divide-black/[0.09] border-t border-b border-black/[0.09]">
            {t.support.faqs.map((item) => {
              const isOpen = openFaq === item.id;
              return (
                <div key={item.id}>
                  <button
                    type="button"
                    aria-expanded={isOpen}
                    onClick={() => setOpenFaq(isOpen ? "" : item.id)}
                    className="flex w-full items-center justify-between gap-6 py-5 text-left text-[16px] font-semibold tracking-[-0.01em] text-[#1D1D1F] sm:text-[18px]"
                  >
                    <span>{item.q}</span>
                    <Plus
                      className={`size-5 shrink-0 text-[#6E6E73] transition-transform duration-300 ${
                        isOpen ? "rotate-45 text-[#1D1D1F]" : ""
                      }`}
                    />
                  </button>
                  <div
                    className={`grid transition-[grid-template-rows,opacity] duration-300 ease-out ${
                      isOpen ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"
                    }`}
                  >
                    <div className="overflow-hidden">
                      <p className="pb-5 text-[14px] leading-[1.7] text-[#515154] sm:text-[15px]">
                        {item.a}
                      </p>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          <div className="mt-10 flex flex-col justify-between gap-4 rounded-[22px] bg-white p-6 sm:flex-row sm:items-center">
            <div>
              <div className="text-[16px] font-semibold text-[#1D1D1F]">
                {t.support.contactTitle}
              </div>
              <p className="mt-1 text-[13px] text-[#6E6E73]">{t.support.contactSubtitle}</p>
            </div>
            <div className="flex flex-wrap gap-2.5">
              <a
                href={`mailto:${CONTACT_EMAIL}`}
                className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#0071E3] px-5 text-[13px] font-medium text-white hover:bg-[#0077ED]"
              >
                <Mail className="size-3.5" />
                <span>{t.support.emailBtn}</span>
              </a>
              <button
                type="button"
                onClick={handleCopyEmail}
                className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#F5F5F7] px-4 text-[13px] font-medium text-[#1D1D1F] hover:bg-[#E8E8ED]"
              >
                {copiedEmail ? (
                  <>
                    <Check className="size-3.5 text-[#0D9488]" />
                    <span>{t.support.copied}</span>
                  </>
                ) : (
                  <>
                    <Copy className="size-3.5 text-[#6E6E73]" />
                    <span>{CONTACT_EMAIL}</span>
                  </>
                )}
              </button>
            </div>
          </div>
        </div>
      </section>

      {/* ====================================================================
          7. APPLE-STYLE FULL PRIVACY POLICY SHEET
         ==================================================================== */}
      {privacySheetOpen ? (
        <div
          role="dialog"
          aria-modal="true"
          aria-labelledby="privacy-sheet-title"
          className="apple-scrim fixed inset-0 z-50 flex items-end justify-center bg-black/55 p-0 backdrop-blur-md sm:items-center sm:p-6"
          onClick={() => setPrivacySheetOpen(false)}
        >
          <div
            className="apple-sheet max-h-[86dvh] w-full max-w-2xl overflow-y-auto rounded-t-[28px] bg-white p-6 text-[#1D1D1F] shadow-2xl sm:rounded-[28px] sm:p-8"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="sticky top-0 -mx-6 -mt-6 mb-5 flex items-center justify-between border-b border-black/[0.06] bg-white/90 px-6 py-4 backdrop-blur-xl sm:-mx-8 sm:-mt-8 sm:px-8">
              <div>
                <h2 id="privacy-sheet-title" className="text-[18px] font-semibold tracking-tight">
                  {t.privacy.sheetTitle}
                </h2>
                <p className="text-[12px] text-[#6E6E73]">{t.privacy.sheetUpdated}</p>
              </div>
              <button
                type="button"
                aria-label={t.privacy.sheetCloseAria}
                onClick={() => setPrivacySheetOpen(false)}
                className="apple-press flex size-8 items-center justify-center rounded-full bg-[#F5F5F7] text-[#1D1D1F] hover:bg-[#E8E8ED]"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="space-y-5 text-[14px] leading-[1.7] text-[#515154]">
              <p>
                <strong className="text-[#1D1D1F]">{t.privacy.sheetIntroLead}</strong>
                {t.privacy.sheetIntroRest}
              </p>

              {t.privacy.clauses.map((clause) => (
                <div key={clause.title}>
                  <h3 className="font-semibold text-[#1D1D1F]">{clause.title}</h3>
                  <p className="mt-1">{clause.body}</p>
                </div>
              ))}

              <p>
                {t.privacy.contactPrefix}{" "}
                <a
                  href={`mailto:${CONTACT_EMAIL}`}
                  className="font-medium text-[#0071E3] underline underline-offset-4"
                >
                  {CONTACT_EMAIL}
                </a>
                .
              </p>
            </div>
          </div>
        </div>
      ) : null}
    </div>
  );
}
