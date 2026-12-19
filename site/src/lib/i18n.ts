export type LocaleCode =
  | "zh-Hans" | "zh-Hant" | "en" | "ja" | "ko" | "de" | "fr" | "es" | "pt" | "ru"
  | "it" | "nl" | "sv" | "da" | "nb" | "fi" | "pl" | "cs" | "hu" | "tr" | "hi" | "th" | "vi" | "ar";

export interface LocaleOption {
  code: LocaleCode;
  nativeName: string;
  shortLabel: string;
  htmlLang: string;
}

export interface PersonaCopy {
  id: "dawn" | "velvet" | "dusk" | "stage";
  name: string;
  summary: string;
  window: string;
  leq: string;
  color: string;
  glow: string;
  axes: [number, number, number, number, number, number];
}

export interface MilestoneShowcaseItem {
  id: "hours500" | "streak30" | "gentleWeek" | "nightOwl";
  shape: "hexagon" | "octagon" | "shield" | "scallop";
  metal: "sapphire" | "gold" | "emerald" | "amethyst";
  num: string;
  unit: string;
  engraving: string;
  achievedDate: string;
  title: string;
  desc: string;
  category: string;
}

export interface SiteStrings {
  pageTitle: string; privacyPageTitle: string; supportPageTitle: string; brand: string;
  nav: { menuLabel: string; overview: string; privacy: string; support: string; appStore: string; languageLabel: string; toggleTheme: string };
  hero: {
    headlineLine1: string; headlineLine2: string; lead: string; slidePrompt: string; slideSuccess: string;
    primaryCta: string; secondaryCta: string; compatibility: string; screenAlt: string;
    metrics: { value: string; label: string }[];
    mock: {
      demoLabel: string; rangeLabel: string; ranges: [string, string, string];
      totalLabel: string; daysLabel: string; daysRatio: (recorded: number, span: number) => string;
      averageLabel: string; weekdays: string; topGearLabel: string;
    };
  };
  scrubLines: string[];
  highlights: {
    title: string; galleryHint: string; features: [string, string, string, string];
    slide1Title1: string; slide1Title2: string; slide1Body: string;
    slide1Stat1Suffix: string; slide1Stat1Label: string; slide1Stat2Label: string;
    heatmapTitle: string; heatmapLegendLow: string; heatmapLegendHigh: string; minPerDaySuffix: string;
    dailyDemoTitle: string; chooseDay: string; averageLabel: string;
    slide2Title1: string; slide2Title2: string; slide2Body: string;
    slide2Presets: { h: number; label: string }[];
    noData: string; ofDay: (pct: string) => string;
    personaTabLabel: string; personaTitle1: string; personaTitle2: string; personaBody: string;
    personaPeakLabel: string; personaAxes: [string, string, string, string, string, string];
    personas: PersonaCopy[];
    milestonesTabLabel: string; milestonesTitle1: string; milestonesTitle2: string; milestonesBody: string;
    milestonesFlipHint: string; milestonesBackLabel: string;
    milestones: MilestoneShowcaseItem[];
    gearTitle: string; gearBody: string; gearPeakLabel: string; gearLevelLabel: string; gearSpanLabel: string;
    slide4Title1: string; slide4Title2: string; slide4Body: string;
    currentTheme: (name: string) => string; themeNames: [string, string, string, string, string];
    posterTotal: string; posterTagline: string;
  };
  privacy: {
    title1: string; title2: string; subtitle: string;
    cards: { val: string; title: string; desc: string }[];
    readFull: string; updatedNote: string; sheetTitle: string; sheetUpdated: string;
    sheetIntroLead: string; sheetIntroRest: string;
    clauses: { title: string; body: string }[];
    contactPrefix: string;
  };
  support: {
    title: string; subtitle: string; quickStepsTitle: string;
    quickSteps: { step: string; title: string; desc: string }[];
    faqs: { id: string; q: string; a: string }[];
    contactTitle: string; contactSubtitle: string;
    emailBtn: string; copyEmail: string; manualCopy: string; copied: string;
    footnote1: string; footnote2: string; copyright: string;
    footerHome: string; footerPrivacy: string; footerSupport: string; footerContact: string;
  };
  formatMinutes: (mins: number) => string;
}

interface RawLocale {
  titles: [string, string, string];
  brand: string;
  nav: { menu: string; overview: string; privacy: string; support: string; appStore: string; lang: string; toggleTheme: string };
  hero: {
    lines: [string, string]; lead: string; slidePrompt: string; slideSuccess: string;
    primaryCta: string; secondaryCta: string; compatibility: string; screenAlt: string;
    metrics: [string, string, string, string];
    mock: [string, string, [string, string, string], string, string, string, string, string, string];
  };
  scrubLines: string[];
  highlights: {
    title: string; galleryHint: string; features: [string, string, string, string];
    slide1: [string, string, string, string, string, string];
    heatmap: [string, string, string, string, string, string, string];
    slide2: [string, string, string];
    presets: [string, string, string];
    noData: string; ofDayTpl: string;
    personaTab: string; persona: [string, string, string, string];
    personaAxes: [string, string, string, string, string, string];
    personas: [string, string][];
    milestonesTab: string;
    milestones: [string, string, string, string, string];
    milestoneItems: [string, string, string][];
    gear: [string, string, string, string, string];
    poster: [string, string, string, string, string, string];
    themes: [string, string, string, string, string];
  };
  privacy: {
    title: [string, string]; subtitle: string;
    cards: [string, string, string][];
    meta: [string, string, string];
    sheet: [string, string, string, string];
    clauses: [string, string][];
  };
  support: {
    header: [string, string, string];
    quickSteps: [string, string][];
    faqs: [string, string][];
    contact: [string, string, string, string, string, string];
    footer: [string, string, string, string, string, string, string];
  };
  minFmt: [string, string, string?, boolean?];
}

const METRIC_VALUES = ["302", "42", "16", "5"] as const;
const PRESET_HOURS = [8, 15, 21] as const;
const FAQ_IDS = ["no-data", "network", "methodology", "devices", "milestones"] as const;
const MILESTONE_SHAPES: Omit<MilestoneShowcaseItem, "title" | "desc" | "category">[] = [
  { id: "hours500", shape: "hexagon", metal: "sapphire", num: "500", unit: "HRS", engraving: "500 HRS", achievedDate: "2025-11-18" },
  { id: "streak30", shape: "octagon", metal: "gold", num: "30", unit: "DAYS", engraving: "30 DAYS", achievedDate: "2026-02-06" },
  { id: "gentleWeek", shape: "shield", metal: "emerald", num: "7D", unit: "SAFE", engraving: "<80 dB · 7 DAYS", achievedDate: "2026-04-12" },
  { id: "nightOwl", shape: "scallop", metal: "amethyst", num: "02", unit: "AM", engraving: "02:00–05:00", achievedDate: "2026-07-19" },
];
const PERSONA_SHAPES: Omit<PersonaCopy, "name" | "summary">[] = [
  { id: "dawn", color: "#F59E0B", glow: "rgba(245,158,11,0.28)", window: "07:00–10:00", leq: "69 dB(A)", axes: [0.92, 0.88, 0.24, 0.78, 0.64, 0.86] },
  { id: "velvet", color: "#14B8A6", glow: "rgba(20,184,166,0.28)", window: "14:00–18:00", leq: "66 dB(A)", axes: [0.84, 0.96, 0.42, 0.82, 0.72, 0.78] },
  { id: "dusk", color: "#6366F1", glow: "rgba(99,102,241,0.32)", window: "21:00–01:00", leq: "73 dB(A)", axes: [0.76, 0.72, 0.95, 0.68, 0.88, 0.74] },
  { id: "stage", color: "#F97316", glow: "rgba(249,115,22,0.3)", window: "18:00–22:00", leq: "79 dB(A)", axes: [0.68, 0.48, 0.78, 0.56, 0.94, 0.91] },
];

function hydrateLocale(raw: RawLocale): SiteStrings {
  const [minUnit, hourUnit, comboMinUnit = minUnit, padMinutes = false] = raw.minFmt;
  const [demoLabel, rangeLabel, ranges, totalLabel, daysLabel, daysUnit, averageLabel, weekdays, topGearLabel] = raw.hero.mock;
  const [slide1Title1, slide1Title2, slide1Body, slide1Stat1Suffix, slide1Stat1Label, slide1Stat2Label] = raw.highlights.slide1;
  const [heatmapTitle, heatmapLegendLow, heatmapLegendHigh, minPerDaySuffix, dailyDemoTitle, chooseDay, averageLabelH] = raw.highlights.heatmap;
  const [slide2Title1, slide2Title2, slide2Body] = raw.highlights.slide2;
  const [personaTitle1, personaTitle2, personaBody, personaPeakLabel] = raw.highlights.persona;
  const [milestonesTitle1, milestonesTitle2, milestonesBody, milestonesFlipHint, milestonesBackLabel] = raw.highlights.milestones;
  const [gearTitle, gearBody, gearPeakLabel, gearLevelLabel, gearSpanLabel] = raw.highlights.gear;
  const [slide4Title1, slide4Title2, slide4Body, themePrefix, posterTotal, posterTagline] = raw.highlights.poster;
  const [readFull, updatedNote, contactPrefix] = raw.privacy.meta;
  const [sheetTitle, sheetUpdated, sheetIntroLead, sheetIntroRest] = raw.privacy.sheet;
  const [title, subtitle, quickStepsTitle] = raw.support.header;
  const [contactTitle, contactSubtitle, emailBtn, copyEmail, manualCopy, copied] = raw.support.contact;
  const [footnote1, footnote2, copyright, footerHome, footerPrivacy, footerSupport, footerContact] = raw.support.footer;

  return {
    pageTitle: raw.titles[0], privacyPageTitle: raw.titles[1], supportPageTitle: raw.titles[2], brand: raw.brand,
    nav: {
      menuLabel: raw.nav.menu, overview: raw.nav.overview, privacy: raw.nav.privacy,
      support: raw.nav.support, appStore: raw.nav.appStore, languageLabel: raw.nav.lang, toggleTheme: raw.nav.toggleTheme,
    },
    hero: {
      headlineLine1: raw.hero.lines[0], headlineLine2: raw.hero.lines[1], lead: raw.hero.lead,
      slidePrompt: raw.hero.slidePrompt, slideSuccess: raw.hero.slideSuccess,
      primaryCta: raw.hero.primaryCta, secondaryCta: raw.hero.secondaryCta,
      compatibility: raw.hero.compatibility, screenAlt: raw.hero.screenAlt,
      metrics: raw.hero.metrics.map((label, i) => ({ value: METRIC_VALUES[i], label })),
      mock: {
        demoLabel, rangeLabel, ranges, totalLabel, daysLabel, averageLabel, weekdays, topGearLabel,
        daysRatio: (recorded, span) => `${recorded} / ${span}${daysUnit}`,
      },
    },
    scrubLines: raw.scrubLines,
    highlights: {
      title: raw.highlights.title, galleryHint: raw.highlights.galleryHint, features: raw.highlights.features,
      slide1Title1, slide1Title2, slide1Body, slide1Stat1Suffix, slide1Stat1Label, slide1Stat2Label,
      heatmapTitle, heatmapLegendLow, heatmapLegendHigh, minPerDaySuffix, dailyDemoTitle, chooseDay, averageLabel: averageLabelH,
      slide2Title1, slide2Title2, slide2Body,
      slide2Presets: raw.highlights.presets.map((label, i) => ({ h: PRESET_HOURS[i], label })),
      noData: raw.highlights.noData, ofDay: (pct) => raw.highlights.ofDayTpl.replace("{pct}", pct),
      personaTabLabel: raw.highlights.personaTab, personaTitle1, personaTitle2, personaBody, personaPeakLabel,
      personaAxes: raw.highlights.personaAxes,
      personas: raw.highlights.personas.map(([name, summary], i) => ({ ...PERSONA_SHAPES[i], name, summary })),
      milestonesTabLabel: raw.highlights.milestonesTab,
      milestonesTitle1, milestonesTitle2, milestonesBody, milestonesFlipHint, milestonesBackLabel,
      milestones: raw.highlights.milestoneItems.map(([title, desc, category], i) => ({ ...MILESTONE_SHAPES[i], title, desc, category })),
      gearTitle, gearBody, gearPeakLabel, gearLevelLabel, gearSpanLabel,
      slide4Title1, slide4Title2, slide4Body,
      currentTheme: (name) => `${themePrefix}${name}`,
      themeNames: raw.highlights.themes, posterTotal, posterTagline,
    },
    privacy: {
      title1: raw.privacy.title[0], title2: raw.privacy.title[1], subtitle: raw.privacy.subtitle,
      cards: raw.privacy.cards.map(([val, t, desc]) => ({ val, title: t, desc })),
      readFull, updatedNote, sheetTitle, sheetUpdated, sheetIntroLead, sheetIntroRest,
      clauses: raw.privacy.clauses.map(([t, body]) => ({ title: t, body })), contactPrefix,
    },
    support: {
      title, subtitle, quickStepsTitle,
      quickSteps: raw.support.quickSteps.map(([t, desc], i) => ({ step: `0${i + 1}`, title: t, desc })),
      faqs: raw.support.faqs.map(([q, a], i) => ({ id: FAQ_IDS[i], q, a })),
      contactTitle, contactSubtitle, emailBtn, copyEmail, manualCopy, copied,
      footnote1, footnote2, copyright, footerHome, footerPrivacy, footerSupport, footerContact,
    },
    formatMinutes: (mins) => {
      const h = Math.floor(mins / 60);
      const m = mins % 60;
      if (h === 0) return `${m}${minUnit}`;
      if (m === 0) return `${h}${hourUnit}`;
      return `${h}${hourUnit} ${padMinutes ? String(m).padStart(2, "0") : m}${comboMinUnit}`;
    },
  };
}

export const LOCALE_OPTIONS: LocaleOption[] = [
  { code: "zh-Hans", nativeName: "简体中文", shortLabel: "简中", htmlLang: "zh-CN" },
  { code: "zh-Hant", nativeName: "繁體中文", shortLabel: "繁中", htmlLang: "zh-TW" },
  { code: "en", nativeName: "English", shortLabel: "EN", htmlLang: "en" },
  { code: "ja", nativeName: "日本語", shortLabel: "JA", htmlLang: "ja" },
  { code: "ko", nativeName: "한국어", shortLabel: "KO", htmlLang: "ko" },
  { code: "de", nativeName: "Deutsch", shortLabel: "DE", htmlLang: "de" },
  { code: "fr", nativeName: "Français", shortLabel: "FR", htmlLang: "fr" },
  { code: "es", nativeName: "Español", shortLabel: "ES", htmlLang: "es" },
  { code: "pt", nativeName: "Português", shortLabel: "PT", htmlLang: "pt-BR" },
  { code: "ru", nativeName: "Русский", shortLabel: "RU", htmlLang: "ru" },
  { code: "it", nativeName: "Italiano", shortLabel: "IT", htmlLang: "it" },
  { code: "nl", nativeName: "Nederlands", shortLabel: "NL", htmlLang: "nl" },
  { code: "sv", nativeName: "Svenska", shortLabel: "SV", htmlLang: "sv" },
  { code: "da", nativeName: "Dansk", shortLabel: "DA", htmlLang: "da" },
  { code: "nb", nativeName: "Norsk bokmål", shortLabel: "NB", htmlLang: "nb" },
  { code: "fi", nativeName: "Suomi", shortLabel: "FI", htmlLang: "fi" },
  { code: "pl", nativeName: "Polski", shortLabel: "PL", htmlLang: "pl" },
  { code: "cs", nativeName: "Čeština", shortLabel: "CS", htmlLang: "cs" },
  { code: "hu", nativeName: "Magyar", shortLabel: "HU", htmlLang: "hu" },
  { code: "tr", nativeName: "Türkçe", shortLabel: "TR", htmlLang: "tr" },
  { code: "hi", nativeName: "हिन्दी", shortLabel: "HI", htmlLang: "hi" },
  { code: "th", nativeName: "ไทย", shortLabel: "TH", htmlLang: "th" },
  { code: "vi", nativeName: "Tiếng Việt", shortLabel: "VI", htmlLang: "vi" },
  { code: "ar", nativeName: "العربية", shortLabel: "AR", htmlLang: "ar" },
];

const LOCALE_FILES = import.meta.glob<{ default: RawLocale }>("./locales/*.json");
const CACHE = new Map<LocaleCode, SiteStrings>();

export async function loadLocale(code: LocaleCode): Promise<SiteStrings> {
  const cached = CACHE.get(code);
  if (cached) return cached;
  const loader = LOCALE_FILES[`./locales/${code}.json`] ?? LOCALE_FILES["./locales/en.json"];
  const strings = hydrateLocale((await loader()).default);
  CACHE.set(code, strings);
  return strings;
}

const STORAGE_KEY = "resonance.site.locale";
const SIMPLE_LOCALES = [
  "en", "ja", "ko", "de", "fr", "es", "pt", "ru",
  "it", "nl", "sv", "da", "nb", "fi", "pl", "cs", "hu", "tr", "hi", "th", "vi", "ar",
] as const;

export function normalizeLocaleTag(tag: string | null | undefined): LocaleCode | null {
  if (!tag) return null;
  const lower = tag.trim().toLowerCase().replace(/_/g, "-");
  if (!lower) return null;
  if (/^zh-(hant|tw|hk|mo)/.test(lower)) return "zh-Hant";
  if (lower.startsWith("zh")) return "zh-Hans";
  if (lower === "no" || lower.startsWith("no-") || lower.startsWith("nn")) return "nb";
  return SIMPLE_LOCALES.find((code) => lower.startsWith(code)) ?? null;
}

export function detectInitialLocale(): LocaleCode {
  if (typeof window === "undefined") return "en";
  const param = normalizeLocaleTag(new URLSearchParams(window.location.search).get("lang"));
  if (param) return param;
  try {
    const saved = normalizeLocaleTag(window.localStorage.getItem(STORAGE_KEY));
    if (saved) return saved;
  } catch { /* ignore private mode storage errors */ }

  const candidates = Array.isArray(navigator.languages) && navigator.languages.length > 0 ? navigator.languages : [navigator.language];
  for (const cand of candidates) {
    const matched = normalizeLocaleTag(cand);
    if (matched) return matched;
  }
  return "en";
}

export function saveLocalePreference(code: LocaleCode): void {
  try {
    window.localStorage.setItem(STORAGE_KEY, code);
  } catch { /* ignore */ }
}
