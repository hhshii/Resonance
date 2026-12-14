import { useEffect, useState } from "react";
import { Navigate, Route, Routes } from "react-router";
import { SiteLayout } from "@/components/Layout";
import { loadLocale, LOCALE_OPTIONS, saveLocalePreference, type LocaleCode, type SiteStrings } from "@/lib/i18n";
import { HomePage } from "@/pages/HomePage";
import { PrivacyPage } from "@/pages/PrivacyPage";
import { SupportPage } from "@/pages/SupportPage";

export default function App({ initialLocale, initialStrings }: { initialLocale: LocaleCode; initialStrings: SiteStrings }) {
  const [locale, setLocale] = useState<LocaleCode>(initialLocale);
  const [strings, setStrings] = useState<SiteStrings>(initialStrings);
  const [unlocked, setUnlocked] = useState(false);

  useEffect(() => {
    const opt = LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];
    document.documentElement.lang = opt.htmlLang;
    document.documentElement.dir = locale === "ar" ? "rtl" : "ltr";
  }, [locale]);

  const handleSelectLocale = async (code: LocaleCode) => {
    const next = await loadLocale(code);
    setStrings(next);
    setLocale(code);
    saveLocalePreference(code);
  };

  return (
    <Routes>
      <Route element={<SiteLayout locale={locale} t={strings} onSelectLocale={handleSelectLocale} unlocked={unlocked} />}>
        <Route index element={<HomePage locale={locale} t={strings} unlocked={unlocked} onUnlock={() => setUnlocked(true)} />} />
        <Route path="/privacy" element={<PrivacyPage t={strings} />} />
        <Route path="/privacy.html" element={<Navigate to="/privacy" replace />} />
        <Route path="/support" element={<SupportPage t={strings} />} />
        <Route path="/support.html" element={<Navigate to="/support" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
