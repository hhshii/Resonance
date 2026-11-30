import { useEffect, useState } from "react";
import { Navigate, Route, Routes, useLocation } from "react-router-dom";
import { SiteLayout } from "@/components/Layout";
import {
  detectInitialLocale,
  LOCALE_OPTIONS,
  saveLocalePreference,
  type LocaleCode,
} from "@/lib/i18n";
import { HomePage } from "@/pages/HomePage";
import { PrivacyPage } from "@/pages/PrivacyPage";
import { SupportPage } from "@/pages/SupportPage";

function ScrollToTop() {
  const { pathname } = useLocation();
  useEffect(() => {
    window.scrollTo(0, 0);
  }, [pathname]);
  return null;
}

export default function App() {
  const [locale, setLocale] = useState<LocaleCode>(detectInitialLocale);

  useEffect(() => {
    const opt = LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];
    document.documentElement.lang = opt.htmlLang;
  }, [locale]);

  const handleSelectLocale = (code: LocaleCode) => {
    setLocale(code);
    saveLocalePreference(code);
  };

  return (
    <>
      <ScrollToTop />
      <Routes>
        <Route
          element={<SiteLayout locale={locale} onSelectLocale={handleSelectLocale} />}
        >
          <Route index element={<HomePage locale={locale} />} />
          <Route path="/privacy" element={<PrivacyPage locale={locale} />} />
          <Route path="/privacy.html" element={<Navigate to="/privacy" replace />} />
          <Route path="/support" element={<SupportPage locale={locale} />} />
          <Route path="/support.html" element={<Navigate to="/support" replace />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Route>
      </Routes>
    </>
  );
}
