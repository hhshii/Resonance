import { ar } from "./locales/ar";
import { cs } from "./locales/cs";
import { da } from "./locales/da";
import { de } from "./locales/de";
import { en } from "./locales/en";
import { es } from "./locales/es";
import { fi } from "./locales/fi";
import { fr } from "./locales/fr";
import { hi } from "./locales/hi";
import { hu } from "./locales/hu";
import { it } from "./locales/it";
import { ja } from "./locales/ja";
import { ko } from "./locales/ko";
import { nb } from "./locales/nb";
import { nl } from "./locales/nl";
import { pl } from "./locales/pl";
import { pt } from "./locales/pt";
import { ru } from "./locales/ru";
import { sv } from "./locales/sv";
import { th } from "./locales/th";
import { tr } from "./locales/tr";
import type { LocaleCode, LocaleOption, SiteStrings } from "./locales/types";
import { vi } from "./locales/vi";
import { zhHans } from "./locales/zh-Hans";
import { zhHant } from "./locales/zh-Hant";

export type { LocaleCode, LocaleOption, SiteStrings } from "./locales/types";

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

  const candidates = Array.isArray(navigator.languages) && navigator.languages.length > 0
    ? navigator.languages
    : [navigator.language];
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

export const STRINGS: Record<LocaleCode, SiteStrings> = {
  "zh-Hans": zhHans, "zh-Hant": zhHant, en, ja, ko, de, fr, es, pt, ru,
  it, nl, sv, da, nb, fi, pl, cs, hu, tr, hi, th, vi, ar,
};
