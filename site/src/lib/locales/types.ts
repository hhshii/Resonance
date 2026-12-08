export type LocaleCode =
  | "zh-Hans" | "zh-Hant" | "en" | "ja" | "ko" | "de" | "fr" | "es" | "pt" | "ru"
  | "it" | "nl" | "sv" | "da" | "nb" | "fi" | "pl" | "cs" | "hu" | "tr" | "hi" | "th" | "vi" | "ar";

export interface LocaleOption {
  code: LocaleCode;
  nativeName: string;
  shortLabel: string;
  htmlLang: string;
}

export function makeMinuteFormatter(
  minUnit: string,
  hourUnit: string,
  comboMinUnit = minUnit,
  padMinutes = false,
): (mins: number) => string {
  return (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m}${minUnit}`;
    if (m === 0) return `${h}${hourUnit}`;
    return `${h}${hourUnit} ${padMinutes ? String(m).padStart(2, "0") : m}${comboMinUnit}`;
  };
}

export interface SiteStrings {
  pageTitle: string; privacyPageTitle: string; supportPageTitle: string; brand: string;
  nav: { menuLabel: string; overview: string; privacy: string; support: string; appStore: string; languageLabel: string };
  hero: {
    productName: string; headlineLine1: string; headlineLine2: string; subtitle: string;
    primaryCta: string; secondaryCta: string; compatibility: string; screenAlt: string;
    mock: {
      demoLabel: string; rangeLabel: string; ranges: [string, string, string];
      totalLabel: string; daysLabel: string; daysRatio: (recorded: number, span: number) => string;
      averageLabel: string; weekdays: string; topGearLabel: string;
    };
  };
  scrubLines: string[];
  highlights: {
    title: string; hint: string; features: [string, string, string, string];
    slide1Title1: string; slide1Title2: string; slide1Body: string;
    slide1Stat1Suffix: string; slide1Stat1Label: string; slide1Stat2Label: string;
    heatmapTitle: string; heatmapLegendLow: string; heatmapLegendHigh: string; minPerDaySuffix: string;
    dailyDemoTitle: string; chooseDay: string; averageLabel: string;
    slide2Title1: string; slide2Title2: string; slide2Body: string;
    slide2Presets: { h: number; label: string }[];
    noData: string; ofDay: (pct: string) => string;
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
