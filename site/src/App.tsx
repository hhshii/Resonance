import { useEffect, useState } from "react";
import { Navigate, Route, Routes, useLocation } from "react-router-dom";
import { SiteLayout, type Locale } from "@/components/Layout";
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
  const [locale, setLocale] = useState<Locale>(() => {
    if (typeof navigator !== "undefined" && navigator.language.toLowerCase().startsWith("en")) {
      return "en";
    }
    return "zh";
  });

  const [dark, setDark] = useState<boolean>(() => {
    if (typeof window === "undefined") return false;
    return window.matchMedia("(prefers-color-scheme: dark)").matches;
  });

  useEffect(() => {
    document.documentElement.classList.toggle("dark", dark);
  }, [dark]);

  useEffect(() => {
    document.documentElement.lang = locale === "zh" ? "zh-CN" : "en";
  }, [locale]);

  return (
    <>
      <ScrollToTop />
      <Routes>
        <Route
          element={
            <SiteLayout
              locale={locale}
              onToggleLocale={() => setLocale((l) => (l === "zh" ? "en" : "zh"))}
              dark={dark}
              onToggleDark={() => setDark((d) => !d)}
            />
          }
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
