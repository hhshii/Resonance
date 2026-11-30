export type LocaleCode =
  | "zh-Hans"
  | "zh-Hant"
  | "en"
  | "ja"
  | "ko"
  | "de"
  | "fr"
  | "es"
  | "pt"
  | "ru";

export interface LocaleOption {
  code: LocaleCode;
  nativeName: string;
  shortLabel: string;
  htmlLang: string;
}

export interface HardwareChapterItem {
  gearIdx: number;
  title: string;
  body: string;
  metricLabel: string;
  metricValue: string;
}

export interface SiteStrings {
  pageTitle: string;
  privacyPageTitle: string;
  supportPageTitle: string;
  brand: string;
  nav: {
    overview: string;
    privacy: string;
    support: string;
    appStore: string;
    languageLabel: string;
  };
  hero: {
    productName: string;
    headlineLine1: string;
    headlineLine2: string;
    subtitle: string;
    primaryCta: string;
    secondaryCta: string;
    screenAlt: string;
    mock: {
      ranges: [string, string, string];
      totalLabel: string;
      totalValues: [string, string, string];
      daysLabel: string;
      daysValues: [string, string, string];
      avgDbLabel: string;
      safeHint: string;
      streakLabel: string;
      streakValues: [string, string, string];
      topGearLabel: string;
      heatmapTitle: string;
      heatmapLegendLow: string;
      heatmapLegendHigh: string;
      avgLineLabel: string;
      minPerDaySuffix: string;
    };
  };
  scrubLines: string[];
  highlights: {
    title: string;
    hint: string;
    prevAria: string;
    nextAria: string;
    slideAria: (n: number) => string;
    slide1Title1: string;
    slide1Title2: string;
    slide1Body: string;
    slide1Stat1Suffix: string;
    slide1Stat1Label: string;
    slide1Stat2Label: string;
    slide2Title1: string;
    slide2Title2: string;
    slide2Body: string;
    slide2Presets: { h: number; label: string }[];
    noData: string;
    ofDay: (pct: string) => string;
    slide3Title1: string;
    slide3Title2: string;
    slide3Body: string;
    shareShort: (pct: number, db: number) => string;
    gearFooter: (hours: string, days: number) => string;
    slide4Title1: string;
    slide4Title2: string;
    slide4Body: string;
    currentTheme: (name: string) => string;
    themeNames: [string, string, string, string, string];
    posterTotal: string;
    posterTagline: string;
  };
  hardwareStory: {
    title: string;
    subtitle: string;
    chapters: HardwareChapterItem[];
    catalogBadge: string;
  };
  privacy: {
    title1: string;
    title2: string;
    subtitle: string;
    cards: { val: string; title: string; desc: string }[];
    readFull: string;
    openStandalone: string;
    updatedNote: string;
    sheetTitle: string;
    sheetUpdated: string;
    sheetCloseAria: string;
    sheetIntroLead: string;
    sheetIntroRest: string;
    clauses: { title: string; body: string }[];
    contactPrefix: string;
  };
  support: {
    title: string;
    subtitle: string;
    quickStepsTitle: string;
    quickSteps: { step: string; title: string; desc: string }[];
    faqs: { id: string; q: string; a: string }[];
    contactTitle: string;
    contactSubtitle: string;
    emailBtn: string;
    copied: string;
    footnote1: string;
    footnote2: string;
    copyright: string;
    footerHome: string;
    footerPrivacy: string;
    footerSupport: string;
    footerContact: string;
  };
  formatMinutes: (mins: number) => string;
  formatGearHours: (zhStr: string, enStr: string) => string;
}
