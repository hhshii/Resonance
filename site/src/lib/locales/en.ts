import type { SiteStrings } from "./types";

export const en: SiteStrings = {
  pageTitle: "Resonance — See the rhythm of your listening.",
  privacyPageTitle: "Privacy Policy — Resonance",
  supportPageTitle: "Support & FAQ — Resonance",
  brand: "Resonance",
  nav: {
    overview: "Overview",
    privacy: "Privacy",
    support: "Support",
    appStore: "Download",
    languageLabel: "Switch language",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "See the rhythm",
    headlineLine2: "of your listening.",
    subtitle:
      "Reads Apple Health’s existing headphone audio records directly on your device — turning years of playback into calm 24-hour profiles, equivalent sound levels, and headphone archives.",
    primaryCta: "Download",
    secondaryCta: "Explore privacy architecture",
    screenAlt: "Resonance interactive overview preview",
    mock: {
      ranges: ["All", "30D", "7D"],
      totalLabel: "Total Playback",
      totalValues: ["861h 04m", "48h 20m", "11h 45m"],
      daysLabel: "Active Days",
      daysValues: ["562 / 759d", "27 / 30d", "7 / 7d"],
      avgDbLabel: "Avg Level",
      safeHint: "95% under 80 dB",
      streakLabel: "Streak",
      streakValues: ["8 days", "6 days", "7 days"],
      topGearLabel: "Top Gear",
      heatmapTitle: "Annual Listening Footprint",
      heatmapLegendLow: "Low",
      heatmapLegendHigh: "High",
      avgLineLabel: "7-day avg",
      minPerDaySuffix: " min/day",
    },
  },
  scrubLines: [
    "No manual logging. No starting from scratch.",
    "Apple Health has quietly kept years of your headphone audio history.",
    "Resonance reads directly on-device and deduplicates overlapping intervals,",
    "computes true energy-weighted sound levels,",
    "and gives every pair of headphones its own lasting record.",
  ],
  highlights: {
    title: "Get the highlights.",
    hint: "Swipe through, or interact directly inside each card",
    prevAria: "Previous highlight",
    nextAria: "Next highlight",
    slideAria: (n) => `Go to highlight ${n}`,
    slide1Title1: "Years of playback.",
    slide1Title2: "Clear at a glance.",
    slide1Body:
      "From the past 7 days to every available record in Apple Health, overlapping samples are deduplicated automatically so totals, daily trends, and your 7-day average stay crisp.",
    slide1Stat1Suffix: " hrs",
    slide1Stat1Label: "759-day demo dataset total",
    slide1Stat2Label: "Time below 80 dB(A)",
    slide2Title1: "360° circadian dial.",
    slide2Title2: "Find your golden hours.",
    slide2Body:
      "All 24 hours distilled into a single acoustic dial. Tap or glide across any hour tick to reveal morning commutes, focus blocks, and late-night sessions.",
    slide2Presets: [
      { h: 8, label: "Morning 08:00" },
      { h: 15, label: "Afternoon 15:00" },
      { h: 21, label: "Evening 21:00" },
    ],
    noData: "No records",
    ofDay: (pct) => `${pct}% of day`,
    slide3Title1: "Every pair of headphones.",
    slide3Title2: "Matched to true form.",
    slide3Body:
      "Recognizes 270+ headphone models across 80+ transparent hardware renders — distinguishing over-ear, in-ear, semi-in-ear, and open-ear forms with side-by-side comparisons.",
    shareShort: (pct, db) => `${pct}% share · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · ${days}-day span`,
    slide4Title1: "Acoustic posters.",
    slide4Title2: "Frame your year in sound.",
    slide4Body:
      "Mix 5 layouts with 5 curated palettes. Every poster is rendered locally in high resolution and shared only when you open the iOS Share Sheet.",
    currentTheme: (name) => `Theme: ${name}`,
    themeNames: ["Obsidian", "Porcelain", "Sapphire", "Sunset", "Titanium"],
    posterTotal: "861h 04m",
    posterTagline: "Morning Listener · 08:00 Peak",
  },
  hardwareStory: {
    title: "Whichever pair you reach for, its story stays.",
    subtitle:
      "Offline form-matched recognition calculates independent sound levels, peak hours, and companionship span for each headphone.",
    catalogBadge: "Offline Catalog · 270+ Models · 80+ Transparent Renders",
    chapters: [
      {
        gearIdx: 0,
        title: "Over-ear immersion for long focus.",
        body: "From deep work to full albums, see total playback, daily pace, and comfortable sound-level ranges for your flagship pair.",
        metricLabel: "Total Playback · Equivalent Level",
        metricValue: "572 hrs · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "In-ear companions built for every commute.",
        body: "Short pauses under 180 seconds merge naturally into one session, capturing the real cadence of daily transit.",
        metricLabel: "Device Share · Peak Window",
        metricValue: "21.4% · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "Open-ear clips, faithfully represented.",
        body: "Never swaps open-ear clips or semi-in-ear buds with sealed silhouettes — every form factor gets its own crisp hardware artwork.",
        metricLabel: "Below 80 dB · Equivalent Level",
        metricValue: "99% · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "Your health data",
    title2: "never leaves your device.",
    subtitle:
      "Resonance is built 100% offline: no accounts, no developer servers, and zero analytics or advertising SDKs. Every calculation and poster render happens locally.",
    cards: [
      {
        val: "Read-Only",
        title: "Apple HealthKit",
        desc: "Requests read-only Headphone Audio Exposure access — never writes, edits, or deletes Health data.",
      },
      {
        val: "0 Bytes",
        title: "Cloud uploads",
        desc: "All totals, equivalent sound levels, and charts are computed strictly on your device.",
      },
      {
        val: "0 SDKs",
        title: "Third-party trackers",
        desc: "Built natively with SwiftUI, Swift Charts, and HealthKit — zero external dependencies.",
      },
      {
        val: "Yours",
        title: "Revoke anytime",
        desc: "Turn off access anytime in Settings; deleting the app immediately clears local caches.",
      },
    ],
    readFull: "Quick-read Privacy Policy",
    openStandalone: "Open Privacy Page",
    updatedNote: "Last updated: 2026-11-25 · Aligned with Apple HealthKit guidelines",
    sheetTitle: "Resonance Privacy Policy",
    sheetUpdated: "Effective & Last Updated: 2026-11-25",
    sheetCloseAria: "Close Privacy Policy",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " is a 100% offline headphone listening statistics app. We never collect, transmit, sell, or share any of your personal or health data.",
    clauses: [
      {
        title: "1. Data We Access",
        body: "With your explicit permission, Resonance requests read-only access to Apple Health's Headphone Audio Exposure records and their associated device metadata (such as headphone name and model identifier). Resonance never writes, modifies, or deletes any records in Apple Health.",
      },
      {
        title: "2. On-Device Processing & Storage",
        body: "All playback totals, 24-hour distributions, trends, energy-weighted sound levels, and headphone shares are computed 100% locally on your iPhone or iPad. Only summary caches and UI preferences stay inside your device's app sandbox — no accounts, developer servers, or cloud sync. Share posters are passed to the system Share Sheet only when you tap Share.",
      },
      {
        title: "3. Apple HealthKit Commitment",
        body: "We never use HealthKit data for advertising, marketing, data mining, or sharing with third parties. Resonance contains zero third-party analytics, ad frameworks, or network trackers.",
      },
      {
        title: "4. Your Control & Deletion",
        body: "Revoke read access anytime in Settings → Health → Data Access & Devices → Resonance. Deleting the app immediately removes all local caches and preferences.",
      },
    ],
    contactPrefix:
      "5. Informational Reference Only & Contact: Playback duration, equivalent sound levels, and ≥80 dB(A) shares are provided for personal awareness only and do not constitute medical advice. Questions? Email",
  },
  support: {
    title: "Support & FAQ.",
    subtitle: "Practical notes on Apple Health permissions, methodology, and device recognition.",
    quickStepsTitle: "No records showing yet? 3 quick checks",
    quickSteps: [
      {
        step: "01",
        title: "Confirm Apple Health has samples",
        desc: "Open Apple Health → Browse → Hearing → Headphone Audio Levels to verify recorded history exists.",
      },
      {
        step: "02",
        title: "Check read-only permission",
        desc: "Go to Settings → Health → Data Access & Devices → Resonance and confirm read access is enabled.",
      },
      {
        step: "03",
        title: "Enable iCloud Health on iPad",
        desc: "If viewing on iPad, make sure Health is enabled under Settings → Apple Account → iCloud.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "Why do I see no listening records?",
        a: "Empty results do not necessarily mean permission was denied. Check: (1) Apple Health → Browse → Hearing → Headphone Audio Levels contains samples; (2) Settings → Health → Data Access & Devices → Resonance has read access turned on; (3) On iPad, iCloud Health sync is enabled.",
      },
      {
        id: "network",
        q: "Why might iOS ask about wireless data access?",
        a: "Resonance runs completely offline and includes no networking code. In certain regions iOS shows a default wireless data prompt on first launch — declining it has zero effect on any feature.",
      },
      {
        id: "methodology",
        q: "How are playback duration and sound levels calculated?",
        a: "Resonance measures recorded audio playback samples from Apple Health (not passive wear time). Overlapping intervals are deduplicated, gaps up to 180 seconds merge into one session, and average sound levels use time-weighted acoustic energy: 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt).",
      },
      {
        id: "devices",
        q: "Why do I see 'Unknown Headphones' or merged devices?",
        a: "Device grouping relies strictly on metadata written to Apple Health. Accessories without model identifiers appear as Unknown Headphones rather than attributing playback to your iPhone or Apple Watch; two identical pairs with the same name may be combined.",
      },
    ],
    contactTitle: "Questions or a headphone model to add?",
    contactSubtitle: "Email the developer directly — usually replies within 48 hours.",
    emailBtn: "Email Developer",
    copied: "Email Copied",
    footnote1:
      "1. Resonance analyzes recorded audio playback samples from Apple Health (not passive wear time). Equivalent sound levels and ≥80 dB(A) shares are for personal reference only and are not medical advice.",
    footnote2:
      "2. Shown figures (861 hrs and headphone shares) are synthetic demo data. “All History” starts from the earliest valid sample currently retained and readable in Apple Health. Requires iOS 18 or later.",
    copyright: "© 2026 Resonance",
    footerHome: "Overview",
    footerPrivacy: "Privacy Policy",
    footerSupport: "Support",
    footerContact: "Contact",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m}m`;
    if (m === 0) return `${h}h`;
    return `${h}h ${String(m).padStart(2, "0")}m`;
  },
  formatGearHours: (_zhStr, enStr) => enStr,
};
