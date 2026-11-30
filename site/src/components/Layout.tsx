import { useEffect, useRef, useState } from "react";
import { Check, ChevronDown, Globe } from "lucide-react";
import { Link, NavLink, Outlet, useLocation } from "react-router-dom";
import { ScrollProgressBar } from "@/components/AppleEffects";
import { LOCALE_OPTIONS, STRINGS, type LocaleCode } from "@/lib/i18n";
import { APP_STORE_URL, CONTACT_EMAIL } from "@/lib/showcase-data";

interface SiteLayoutProps {
  locale: LocaleCode;
  onSelectLocale: (code: LocaleCode) => void;
}

export function SiteLayout({ locale, onSelectLocale }: SiteLayoutProps) {
  const { pathname } = useLocation();
  const t = STRINGS[locale];
  const currentLocaleOpt =
    LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];

  const [navScrolled, setNavScrolled] = useState(false);
  const [langMenuOpen, setLangMenuOpen] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const langMenuRef = useRef<HTMLDivElement | null>(null);
  const headerRef = useRef<HTMLElement | null>(null);

  // Close mobile dropdown on route change
  useEffect(() => {
    setMobileMenuOpen(false);
    setLangMenuOpen(false);
  }, [pathname]);

  useEffect(() => {
    const onScroll = () => setNavScrolled(window.scrollY > 12);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => {
    if (!langMenuOpen && !mobileMenuOpen) return;
    const onDown = (e: MouseEvent) => {
      const target = e.target as Node;
      if (langMenuOpen && langMenuRef.current && !langMenuRef.current.contains(target)) {
        setLangMenuOpen(false);
      }
      if (mobileMenuOpen && headerRef.current && !headerRef.current.contains(target)) {
        setMobileMenuOpen(false);
      }
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setLangMenuOpen(false);
        setMobileMenuOpen(false);
      }
    };
    document.addEventListener("mousedown", onDown);
    window.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onDown);
      window.removeEventListener("keydown", onKey);
    };
  }, [langMenuOpen, mobileMenuOpen]);

  const isPrivacyRoute = pathname === "/privacy";

  return (
    <div className="flex min-h-dvh flex-col bg-white text-[#1D1D1F]">
      {/* Apple 48px Translucent Local Navigation (single-line safe across all 10 locales) */}
      <header
        ref={headerRef}
        className={`sticky top-0 z-40 border-b ${
          isPrivacyRoute
            ? `apple-local-nav-dark text-[#F5F5F7] ${navScrolled || mobileMenuOpen ? "border-white/[0.1]" : "border-transparent"}`
            : `apple-local-nav text-[#1D1D1F] ${navScrolled || mobileMenuOpen ? "border-black/[0.08]" : "border-transparent"}`
        }`}
      >
        <div className="mx-auto flex h-12 max-w-[1024px] items-center justify-between gap-2 px-4 sm:px-6">
          <Link to="/" className="flex shrink-0 items-center gap-2 whitespace-nowrap">
            <img
              src="/icon.png"
              alt={t.brand}
              className="size-6 shrink-0 rounded-[6px] shadow-[0_1px_2px_rgba(0,0,0,0.16)]"
            />
            <span className="text-[16px] font-semibold tracking-[-0.02em] sm:text-[17px]">
              {t.brand}
            </span>
          </Link>

          <nav
            className="flex shrink-0 items-center gap-2 text-[12px] md:gap-5"
            aria-label="Primary"
          >
            {/* Desktop inline links (>= md, guaranteed single-line) */}
            <NavLink
              to="/"
              end
              className={({ isActive }) =>
                `hidden whitespace-nowrap transition-opacity md:inline ${
                  isActive ? "font-semibold opacity-100" : "opacity-75 hover:opacity-100"
                }`
              }
            >
              {t.nav.overview}
            </NavLink>
            <NavLink
              to="/privacy"
              className={({ isActive }) =>
                `hidden whitespace-nowrap transition-opacity md:inline ${
                  isActive ? "font-semibold opacity-100" : "opacity-75 hover:opacity-100"
                }`
              }
            >
              {t.nav.privacy}
            </NavLink>
            <NavLink
              to="/support"
              className={({ isActive }) =>
                `hidden whitespace-nowrap transition-opacity md:inline ${
                  isActive ? "font-semibold opacity-100" : "opacity-75 hover:opacity-100"
                }`
              }
            >
              {t.nav.support}
            </NavLink>

            {/* Mobile Apple Local Nav Chevron Trigger (< md) */}
            <button
              type="button"
              aria-label="Navigation menu"
              aria-expanded={mobileMenuOpen}
              onClick={() => {
                setMobileMenuOpen((v) => !v);
                setLangMenuOpen(false);
              }}
              className={`apple-press inline-flex size-7 shrink-0 items-center justify-center rounded-full md:hidden ${
                isPrivacyRoute
                  ? "text-white/85 hover:bg-white/[0.12]"
                  : "text-[#1D1D1F]/80 hover:bg-black/[0.06]"
              }`}
            >
              <ChevronDown
                className={`size-4 transition-transform duration-200 ${
                  mobileMenuOpen ? "rotate-180" : ""
                }`}
              />
            </button>

            {/* Compact 10-Language Switcher */}
            <div ref={langMenuRef} className="relative shrink-0">
              <button
                type="button"
                aria-label={t.nav.languageLabel}
                aria-expanded={langMenuOpen}
                onClick={() => {
                  setLangMenuOpen((v) => !v);
                  setMobileMenuOpen(false);
                }}
                className={`apple-press inline-flex h-7 items-center gap-1 rounded-full px-2.5 text-[12px] font-medium whitespace-nowrap ${
                  isPrivacyRoute
                    ? "bg-white/[0.12] text-white hover:bg-white/[0.18]"
                    : "bg-black/[0.045] text-[#1D1D1F] hover:bg-black/[0.08]"
                }`}
              >
                <Globe className="size-3.5 shrink-0 opacity-70" />
                <span>{currentLocaleOpt.shortLabel}</span>
              </button>

              {langMenuOpen ? (
                <div
                  role="menu"
                  className="apple-sheet absolute right-0 mt-2 w-40 origin-top-right overflow-hidden rounded-2xl bg-white/95 p-1.5 text-[#1D1D1F] shadow-[0_18px_40px_-12px_rgba(0,0,0,0.24)] ring-1 ring-black/[0.08] backdrop-blur-xl"
                >
                  {LOCALE_OPTIONS.map((opt) => {
                    const selected = opt.code === locale;
                    return (
                      <button
                        key={opt.code}
                        type="button"
                        role="menuitemradio"
                        aria-checked={selected}
                        onClick={() => {
                          onSelectLocale(opt.code);
                          setLangMenuOpen(false);
                        }}
                        className={`flex w-full items-center justify-between rounded-xl px-3 py-1.5 text-left text-[13px] whitespace-nowrap transition-colors ${
                          selected
                            ? "bg-[#0071E3] font-medium text-white"
                            : "text-[#1D1D1F] hover:bg-black/[0.05]"
                        }`}
                      >
                        <span>{opt.nativeName}</span>
                        {selected ? <Check className="size-3.5 shrink-0" /> : null}
                      </button>
                    );
                  })}
                </div>
              ) : null}
            </div>

            {/* Direct App Store Link (strictly single-line) */}
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="apple-press inline-flex h-7 shrink-0 items-center rounded-full bg-[#0071E3] px-3 text-[12px] font-medium whitespace-nowrap text-white hover:bg-[#0077ED] sm:px-3.5"
            >
              {t.nav.appStore}
            </a>
          </nav>
        </div>

        {/* Apple-style Expandable Mobile Local Nav Tray */}
        <div
          className={`grid transition-[grid-template-rows,opacity] duration-250 ease-out md:hidden ${
            mobileMenuOpen ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"
          }`}
        >
          <div className="overflow-hidden">
            <div
              className={`border-t px-4 py-2 ${
                isPrivacyRoute ? "border-white/[0.08]" : "border-black/[0.06]"
              }`}
            >
              <div className="flex flex-col divide-y divide-current/10 text-[14px]">
                {[
                  { to: "/", label: t.nav.overview, end: true },
                  { to: "/privacy", label: t.nav.privacy, end: false },
                  { to: "/support", label: t.nav.support, end: false },
                ].map((item) => (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    end={item.end}
                    onClick={() => setMobileMenuOpen(false)}
                    className={({ isActive }) =>
                      `py-3 transition-opacity ${
                        isActive ? "font-semibold opacity-100" : "opacity-75"
                      }`
                    }
                  >
                    {item.label}
                  </NavLink>
                ))}
              </div>
            </div>
          </div>
        </div>

        <ScrollProgressBar />
      </header>

      <main className="flex-1">
        <Outlet />
      </main>

      {/* Apple-Style Unified Footer */}
      <footer className="bg-[#F5F5F7] text-[#6E6E73]">
        <div className="mx-auto max-w-[1024px] px-5 py-10 text-[12px] leading-relaxed sm:px-6">
          <div className="space-y-1.5 border-b border-black/[0.08] pb-5 text-[#86868B]">
            <p>{t.support.footnote1}</p>
            <p>{t.support.footnote2}</p>
          </div>
          <div className="flex flex-col justify-between gap-3 pt-5 sm:flex-row sm:items-center">
            <span>{t.support.copyright}</span>
            <div className="flex flex-wrap items-center gap-x-5 gap-y-2">
              <Link to="/" className="transition-colors hover:text-[#1D1D1F] hover:underline">
                {t.support.footerHome}
              </Link>
              <Link
                to="/privacy"
                className="transition-colors hover:text-[#1D1D1F] hover:underline"
              >
                {t.support.footerPrivacy}
              </Link>
              <Link
                to="/support"
                className="transition-colors hover:text-[#1D1D1F] hover:underline"
              >
                {t.support.footerSupport}
              </Link>
              <a
                href={`mailto:${CONTACT_EMAIL}`}
                className="transition-colors hover:text-[#1D1D1F] hover:underline"
              >
                {t.support.footerContact}
              </a>
            </div>
          </div>
        </div>
      </footer>
    </div>
  );
}
