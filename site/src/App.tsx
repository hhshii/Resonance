import { useEffect, useState } from "react";
import { Navigate, Route, Routes } from "react-router";
import { SiteLayout } from "@/components/Layout";
import { detectInitialLocale, LOCALE_OPTIONS, saveLocalePreference, type LocaleCode } from "@/lib/i18n";
import { HomePage } from "@/pages/HomePage";
import { PrivacyPage } from "@/pages/PrivacyPage";
import { SupportPage } from "@/pages/SupportPage";

export default function App() {
  const [locale, setLocale] = useState<LocaleCode>(detectInitialLocale);
  const [unlocked, setUnlocked] = useState(false);

  useEffect(() => {
    const opt = LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];
    document.documentElement.lang = opt.htmlLang;
    document.documentElement.dir = locale === "ar" ? "rtl" : "ltr";
  }, [locale]);

  const handleSelectLocale = (code: LocaleCode) => {
    setLocale(code);
    saveLocalePreference(code);
  };

  return (
    <Routes>
      <Route element={<SiteLayout locale={locale} onSelectLocale={handleSelectLocale} unlocked={unlocked} />}>
        <Route index element={<HomePage locale={locale} unlocked={unlocked} onUnlock={() => setUnlocked(true)} />} />
        <Route path="/privacy" element={<PrivacyPage locale={locale} />} />
        <Route path="/privacy.html" element={<Navigate to="/privacy" replace />} />
        <Route path="/support" element={<SupportPage locale={locale} />} />
        <Route path="/support.html" element={<Navigate to="/support" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
