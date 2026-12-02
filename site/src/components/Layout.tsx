import { useEffect, useLayoutEffect, useRef, useState, type KeyboardEvent as ReactKeyboardEvent } from "react";
import { Check, ChevronDown, Globe } from "lucide-react";
import { Link, NavLink, Outlet, useLocation, useNavigationType } from "react-router-dom";
import { ScrollProgressBar } from "@/components/AppleEffects";
import { LOCALE_OPTIONS, STRINGS, type LocaleCode } from "@/lib/i18n";
import { APP_STORE_URL, CONTACT_EMAIL } from "@/lib/showcase-data";
import "./surfaces.css";

interface SiteLayoutProps {
  locale: LocaleCode;
  onSelectLocale: (code: LocaleCode) => void;
}

export function SiteLayout({ locale, onSelectLocale }: SiteLayoutProps) {
  const { pathname, hash, key } = useLocation();
  const navigationType = useNavigationType();
  const previousPage = useRef<{ pathname: string; key: string } | null>(null);
  const positions = useRef(new Map<string, number>());
  const mainRef = useRef<HTMLElement>(null);
  const t = STRINGS[locale];
  const currentLocaleOpt =
    LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];

  const [navScrolled, setNavScrolled] = useState(false);
  const [langMenuOpen, setLangMenuOpen] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const langMenuRef = useRef<HTMLDivElement | null>(null);
  const langTriggerRef = useRef<HTMLButtonElement>(null);
  const mobileTriggerRef = useRef<HTMLButtonElement>(null);
  const mobileMenuRef = useRef<HTMLDivElement>(null);
  const navSentinelRef = useRef<HTMLSpanElement>(null);
  const initialMenuIndex = useRef(0);

  useLayoutEffect(() => {
    if (!langMenuOpen) return;
    const options = langMenuRef.current?.querySelectorAll<HTMLButtonElement>(
      '[role="menuitemradio"]',
    );
    options?.[initialMenuIndex.current]?.focus();
  }, [langMenuOpen]);

  const onLanguageKey = (event: ReactKeyboardEvent<HTMLDivElement>) => {
    const options = Array.from(
      event.currentTarget.querySelectorAll<HTMLButtonElement>('[role="menuitemradio"]'),
    );
    const index = options.indexOf(document.activeElement as HTMLButtonElement);
    let next: number;
    switch (event.key) {
      case "ArrowDown":
        next = (index + 1) % options.length;
        break;
      case "ArrowUp":
        next = (index - 1 + options.length) % options.length;
        break;
      case "Home":
        next = 0;
        break;
      case "End":
        next = options.length - 1;
        break;
      case "Tab":
        langTriggerRef.current?.focus({ preventScroll: true });
        setLangMenuOpen(false);
        return;
      default:
        return;
    }
    event.preventDefault();
    options[next].focus();
  };

  useLayoutEffect(() => {
    const previous = history.scrollRestoration;
    history.scrollRestoration = "manual";
    return () => { history.scrollRestoration = previous; };
  }, []);

  useLayoutEffect(() => {
    const previous = previousPage.current;
    if (previous?.key !== key) {
      setMobileMenuOpen(false);
      setLangMenuOpen(false);
      const anchor = hash && document.getElementById(hash.slice(1));
      const saved = navigationType === "POP" ? positions.current.get(key) : undefined;
      if (previous) {
        (anchor || mainRef.current)?.focus({ preventScroll: true });
      }
      if (saved !== undefined) {
        window.scrollTo({ top: saved, behavior: "instant" });
      } else if (anchor) {
        const smooth = previous?.pathname === pathname && navigationType !== "POP" &&
          !window.matchMedia("(prefers-reduced-motion: reduce)").matches;
        anchor.scrollIntoView({ behavior: smooth ? "smooth" : "instant" });
      } else if (previous) {
        window.scrollTo({ top: 0, behavior: "instant" });
      }
      previousPage.current = { pathname, key };
    }
    const remember = () => { positions.current.set(key, window.scrollY); };
    remember();
    window.addEventListener("scroll", remember, { passive: true });
    return () => window.removeEventListener("scroll", remember);
  }, [pathname, hash, key, navigationType]);

  useEffect(() => {
    if (!mobileMenuOpen) return;
    const desktop = window.matchMedia("(min-width: 48rem)");
    const closeOnDesktop = () => { if (desktop.matches) setMobileMenuOpen(false); };
    desktop.addEventListener("change", closeOnDesktop);
    return () => desktop.removeEventListener("change", closeOnDesktop);
  }, [mobileMenuOpen]);

  useEffect(() => {
    const sentinel = navSentinelRef.current;
    if (!sentinel) return;
    const observer = new IntersectionObserver(([entry]) => setNavScrolled(!entry.isIntersecting));
    observer.observe(sentinel);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    if (!langMenuOpen && !mobileMenuOpen) return;
    const onDown = (e: PointerEvent) => {
      const target = e.target as Node;
      if (langMenuOpen && langMenuRef.current && !langMenuRef.current.contains(target)) {
        setLangMenuOpen(false);
      }
      if (mobileMenuOpen && mobileMenuRef.current && !mobileMenuRef.current.contains(target)) {
        setMobileMenuOpen(false);
      }
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        (langMenuOpen ? langTriggerRef : mobileTriggerRef).current?.focus({ preventScroll: true });
        setLangMenuOpen(false);
        setMobileMenuOpen(false);
      }
    };
    document.addEventListener("pointerdown", onDown);
    window.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("pointerdown", onDown);
      window.removeEventListener("keydown", onKey);
    };
  }, [langMenuOpen, mobileMenuOpen]);

  const isPrivacyRoute = pathname === "/privacy";

  return (
    <div className="relative flex min-h-dvh flex-col bg-white text-[#1D1D1F]">
      <span ref={navSentinelRef} aria-hidden="true" className="pointer-events-none absolute left-0 top-0 h-[12px] w-px" />
      {/* Apple 48px Translucent Local Navigation (single-line safe across all 10 locales) */}
      <header
        className={`sticky top-0 z-40 border-b ${
          isPrivacyRoute
            ? `apple-local-nav-dark text-[#F5F5F7] ${navScrolled || mobileMenuOpen ? "border-white/[0.1]" : "border-transparent"}`
            : `apple-local-nav text-[#1D1D1F] ${navScrolled || mobileMenuOpen ? "border-black/[0.08]" : "border-transparent"}`
        }`}
      >
        <div className="mx-auto flex h-12 max-w-[1024px] items-center justify-between gap-2 px-4 max-[22rem]:px-2 sm:px-6">
          <Link to="/" className="flex min-w-0 items-center gap-2 whitespace-nowrap max-[22rem]:gap-1">
            <img
              src="/icon.png"
              alt=""
              className="size-6 shrink-0 rounded-[6px] shadow-[0_1px_2px_rgba(0,0,0,0.16)]"
            />
            <span className="truncate text-[16px] font-semibold tracking-[-0.02em] sm:text-[17px]">
              {t.brand}
            </span>
          </Link>

          <nav
            className="flex shrink-0 items-center gap-2 text-[12px] max-[22rem]:gap-0.5 md:gap-5"
            aria-label={t.nav.menuLabel}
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
            <div
              ref={mobileMenuRef}
              className="md:hidden"
              onBlur={(event) => {
                if (!event.currentTarget.contains(event.relatedTarget)) setMobileMenuOpen(false);
              }}
            >
              <button
                ref={mobileTriggerRef}
                type="button"
                aria-label={t.nav.menuLabel}
                aria-controls="mobile-navigation"
                aria-expanded={mobileMenuOpen}
                onClick={() => {
                  setMobileMenuOpen((v) => !v);
                  setLangMenuOpen(false);
                }}
                className={`apple-press relative inline-flex size-7 shrink-0 items-center justify-center rounded-full before:absolute before:-inset-y-2 before:-inset-x-1 ${
                  isPrivacyRoute
                    ? "text-white/85 hover:bg-white/[0.12]"
                    : "text-[#1D1D1F]/80 hover:bg-black/[0.06]"
                }`}
              >
                <ChevronDown
                  className={`size-4 transition-transform duration-200 motion-reduce:transition-none ${
                    mobileMenuOpen ? "rotate-180" : ""
                  }`}
                />
              </button>
              {/* Apple-style Expandable Mobile Local Nav Tray */}
              <div
                id="mobile-navigation"
                inert={!mobileMenuOpen}
                className={`mobile-nav-tray absolute inset-x-0 top-full grid ${
                  mobileMenuOpen ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"
                }`}
              >
                <div className="overflow-hidden">
                  <div
                    className={`border-y px-4 py-2 ${
                      isPrivacyRoute ? "border-white/[0.08] bg-[#0c0c0e]" : "border-black/[0.06] bg-white"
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
            </div>

            {/* Compact 10-Language Switcher */}
            <div ref={langMenuRef} className="relative shrink-0">
              <button
                ref={langTriggerRef}
                type="button"
                aria-label={t.nav.languageLabel}
                aria-haspopup="menu"
                aria-controls="site-languages"
                aria-expanded={langMenuOpen}
                onKeyDown={(event) => {
                  if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
                  event.preventDefault();
                  initialMenuIndex.current = event.key === "ArrowUp" ? LOCALE_OPTIONS.length - 1 : 0;
                  setLangMenuOpen(true);
                  setMobileMenuOpen(false);
                }}
                onClick={() => {
                  initialMenuIndex.current = 0;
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

              <div
                id="site-languages"
                role="menu"
                aria-label={t.nav.languageLabel}
                inert={!langMenuOpen}
                data-open={langMenuOpen}
                onKeyDown={onLanguageKey}
                className="language-popover absolute right-0 mt-2 max-h-[calc(100dvh-3.5rem)] w-40 origin-top-right overflow-y-auto overscroll-contain rounded-2xl bg-white/95 p-1.5 text-[#1D1D1F] shadow-[0_18px_40px_-12px_rgba(0,0,0,0.24)] ring-1 ring-black/[0.08] backdrop-blur-xl"
              >
                {LOCALE_OPTIONS.map((opt) => {
                  const selected = opt.code === locale;
                  return (
                    <button
                      key={opt.code}
                      type="button"
                      role="menuitemradio"
                      tabIndex={-1}
                      aria-checked={selected}
                      onClick={() => {
                        langTriggerRef.current?.focus({ preventScroll: true });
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
            </div>

            {/* Direct App Store Link (strictly single-line) */}
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="apple-press inline-flex h-7 shrink-0 items-center rounded-full bg-[#0071E3] px-3 text-[12px] font-medium whitespace-nowrap text-white hover:bg-[#0077ED] max-[22rem]:px-2 sm:px-3.5"
            >
              {t.nav.appStore}
            </a>
          </nav>
        </div>


        <ScrollProgressBar />
      </header>

      <main ref={mainRef} tabIndex={-1} className="flex-1 outline-none">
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
