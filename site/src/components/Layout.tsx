import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { flushSync } from "react-dom";
import { Check, Globe, Menu, Moon, Sun } from "lucide-react";
import { Link, Outlet, useLocation, useNavigate, useNavigationType } from "react-router";
import { RailRivet } from "@/components/OpticalBackdrops";
import { isSweepPlaying, sweepFrom, sweepPage, type SweepOptions } from "@/components/liquid-glass/glass-sweep";
import { GLASS_COPY } from "@/lib/glass-copy";
import { LOCALE_OPTIONS, STRINGS, type LocaleCode } from "@/lib/i18n";
import { APP_STORE_URL, CONTACT_EMAIL } from "@/lib/showcase-data";
import { useSiteTheme } from "@/lib/theme";

// Liquid Glass UI's theme sweep (MIT), with its destination palettes.
const themeTurn = {
  look: "band", gather: 620, hold: 1, strike: 1, snap: 440, release: 220,
  run: 2700, tight: 28, curve: 0.12, alpha: 1.1, brightness: 1.15, dim: 1.15,
  swell: 0.15, tones: 0, soft: 1.2, dusk: 0.09,
} satisfies NonNullable<SweepOptions["tune"]>;

const themePalettes = {
  dark: { a: [0.6845, 0.4668, 0.5485], b: [0.3523, 0.3275, 0.4449], c: [0.5, 0.5, 0.5], d: [0.8777, 0.2144, 0.525] },
  light: { a: [0.2145, 0.5587, 0.8347], b: [0.258, 0.2285, 0.173], c: [0.5, 0.5, 0.5], d: [0.3511, 0.9302, 0.6401] },
} satisfies Record<"dark" | "light", NonNullable<NonNullable<SweepOptions["tune"]>["palette"]>>;

interface SiteLayoutProps {
  locale: LocaleCode;
  onSelectLocale: (code: LocaleCode) => void;
  unlocked: boolean;
}

export function SiteLayout({ locale, onSelectLocale, unlocked }: SiteLayoutProps) {
  const { pathname, hash, key } = useLocation();
  const navigate = useNavigate();
  const navigationType = useNavigationType();
  const previousPage = useRef<{ pathname: string; key: string } | null>(null);
  const positions = useRef(new Map<string, number>());
  const contentRef = useRef<HTMLDivElement>(null);
  const mainRef = useRef<HTMLElement>(null);
  const t = STRINGS[locale];
  const glassCopy = GLASS_COPY[locale];
  const { theme, toggleTheme } = useSiteTheme();
  const currentLocaleOpt = LOCALE_OPTIONS.find((o) => o.code === locale) ?? LOCALE_OPTIONS[0];

  const [navScrolled, setNavScrolled] = useState(false);
  const [langMenuOpen, setLangMenuOpen] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const langMenuRef = useRef<HTMLDivElement>(null);
  const mobileMenuRef = useRef<HTMLDivElement>(null);

  function turnTheme(button: HTMLButtonElement) {
    if (isSweepPlaying()) return;
    const next = theme === "dark" ? "light" : "dark";
    const { at, keep, above } = sweepFrom(button, "center");
    const change = () => {
      flushSync(toggleTheme);
      const settleColors = new ResizeObserver(() => {
        settleColors.disconnect();
        for (const animation of document.getAnimations()) {
          if (animation instanceof CSSTransition && animation.playState === "running" && animation.transitionProperty.endsWith("color")) {
            animation.finish();
          }
        }
      });
      settleColors.observe(document.documentElement);
    };
    const played = sweepPage({
      at, keep, above, from: "top", colors: null,
      tune: { ...themeTurn, palette: themePalettes[next] },
      work: Promise.resolve(), change,
    });
    if (!played) change();
  }

  useLayoutEffect(() => {
    const previous = history.scrollRestoration;
    history.scrollRestoration = "manual";
    return () => { history.scrollRestoration = previous; };
  }, []);

  useLayoutEffect(() => {
    const content = contentRef.current;
    if (!content) return;
    const getScrollArea = () => getComputedStyle(content).overflowY === "auto" ? content : null;
    let scrollArea = getScrollArea();
    const scrollTop = () => scrollArea?.scrollTop ?? window.scrollY;
    const scrollTo = (top: number, behavior: ScrollBehavior = "instant") => {
      (scrollArea ?? window).scrollTo({ top, behavior });
    };
    const previous = previousPage.current;
    if (previous?.key !== key) {
      if (previous?.pathname === pathname) {
        positions.current.set(previous.key, scrollTop());
      }
      setLangMenuOpen(false);
      setMobileMenuOpen(false);
      const anchor = hash && document.getElementById(hash.slice(1));
      const saved = navigationType === "POP" ? positions.current.get(key) : undefined;
      if (previous) (anchor || mainRef.current)?.focus({ preventScroll: true });
      if (saved !== undefined) {
        scrollTo(saved);
      } else if (anchor) {
        const smooth = previous?.pathname === pathname && navigationType !== "POP" &&
          !window.matchMedia("(prefers-reduced-motion: reduce)").matches;
        const behavior = smooth ? "smooth" : "instant";
        if (scrollArea) {
          const top = anchor.getBoundingClientRect().top - scrollArea.getBoundingClientRect().top + scrollArea.scrollTop;
          scrollTo(top, behavior);
        } else {
          anchor.scrollIntoView({ behavior });
        }
      } else if (previous) {
        scrollTo(0);
      }
      previousPage.current = { pathname, key };
    }
    let pastNav: boolean | undefined;
    const remember = () => {
      const top = scrollTop();
      positions.current.set(key, top);
      const scrolled = top >= 12;
      if (scrolled !== pastNav) {
        pastNav = scrolled;
        setNavScrolled(scrolled);
      }
    };
    const onResize = () => {
      const next = getScrollArea();
      if (next === scrollArea) return;
      scrollArea = next;
      scrollTo(positions.current.get(key) ?? 0);
      remember();
    };
    remember();
    window.addEventListener("scroll", remember, { passive: true });
    content.addEventListener("scroll", remember, { passive: true });
    window.addEventListener("resize", onResize, { passive: true });
    return () => {
      window.removeEventListener("scroll", remember);
      content.removeEventListener("scroll", remember);
      window.removeEventListener("resize", onResize);
    };
  }, [pathname, hash, key, navigationType]);

  useEffect(() => {
    if (!langMenuOpen && !mobileMenuOpen) return;
    const onPointerDown = (event: PointerEvent) => {
      const target = event.target as Node;
      if (langMenuOpen && langMenuRef.current && !langMenuRef.current.contains(target)) setLangMenuOpen(false);
      if (mobileMenuOpen && mobileMenuRef.current && !mobileMenuRef.current.contains(target)) setMobileMenuOpen(false);
    };
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key !== "Escape") return;
      setLangMenuOpen(false);
      setMobileMenuOpen(false);
    };
    document.addEventListener("pointerdown", onPointerDown);
    window.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("pointerdown", onPointerDown);
      window.removeEventListener("keydown", onKeyDown);
    };
  }, [langMenuOpen, mobileMenuOpen]);

  const isLockedLanding = pathname === "/" && !unlocked && !hash;
  const navItems = [
    { to: "/", label: t.nav.overview, end: true },
    { to: "/privacy", label: t.nav.privacy, end: false },
    { to: "/support", label: t.nav.support, end: false },
  ];
  const footerLinks = [
    { to: "/", label: t.support.footerHome },
    { to: "/privacy", label: t.support.footerPrivacy },
    { to: "/support", label: t.support.footerSupport },
  ];
  const navDark = theme === "dark";
  const iconBtnClass = navDark
    ? "border-white/[0.12] bg-white/[0.06] text-white/85 hover:bg-white/[0.13] hover:text-white"
    : "border-black/[0.08] bg-black/[0.03] text-[#1D1D1F]/80 hover:bg-black/[0.065] hover:text-[#1D1D1F]";
  const popoverClass = navDark
    ? "border-white/[0.12] bg-[#14161C]/95 text-[#F5F5F7] shadow-[0_24px_48px_-12px_rgba(0,0,0,0.65)]"
    : "border-black/[0.08] bg-white/95 text-[#1D1D1F] shadow-[0_24px_48px_-12px_rgba(15,23,42,0.18)]";

  return (
    <div className={`site-layout relative flex flex-col bg-(--bg) text-(--fg) ${isLockedLanding ? "h-dvh overflow-hidden" : "min-h-dvh"}`}>
      <header
        data-scrolled={navScrolled ? "true" : "false"}
        className={`apple-site-header top-0 z-40 shrink-0 border-b ${isLockedLanding ? "relative" : "sticky"} ${
          navScrolled || isLockedLanding ? "border-rail" : "border-transparent"
        } text-(--fg)`}
      >
        <div className="glass-rail-shell flex h-(--site-nav-row-height) items-center justify-between gap-2 px-3 sm:px-6">
          <RailRivet position="bottom-left" tone={navDark ? "dark" : "auto"} />
          <RailRivet position="bottom-right" tone={navDark ? "dark" : "auto"} />

          <Link to="/" className="flex min-w-0 items-center gap-2.5 whitespace-nowrap max-[22rem]:gap-1.5">
            <img src="/icon.png" alt="" className="size-6 shrink-0 rounded-[6px] shadow-[0_1px_3px_rgba(0,0,0,0.2)] sm:size-7 sm:rounded-[7px]" />
            <span className="truncate text-[16px] font-semibold tracking-[-0.025em] sm:text-[17px]">{t.brand}</span>
          </Link>

          <nav aria-label={t.nav.menuLabel} className="absolute left-1/2 hidden -translate-x-1/2 items-center gap-7 text-[13px] md:flex">
            {navItems.map((item) => {
              const isActive = item.end ? pathname === item.to : pathname.startsWith(item.to);
              return (
                <Link
                  key={item.to}
                  to={item.to}
                  aria-current={isActive ? "page" : undefined}
                  className={`whitespace-nowrap transition-opacity ${
                    isActive ? "font-semibold opacity-100" : "font-normal opacity-60 hover:opacity-100"
                  }`}
                >
                  {item.label}
                </Link>
              );
            })}
          </nav>

          <div className="flex shrink-0 items-center gap-1.5 sm:gap-2">
            <button
              type="button"
              aria-label={glassCopy.toggleTheme}
              onClick={(event) => turnTheme(event.currentTarget)}
              className={`inline-flex size-8 shrink-0 cursor-pointer items-center justify-center rounded-full border transition-colors ${iconBtnClass}`}
            >
              {theme === "dark" ? <Sun aria-hidden="true" className="size-3.5" /> : <Moon aria-hidden="true" className="size-3.5" />}
            </button>

            <div ref={mobileMenuRef} className="relative md:hidden">
              <button
                type="button"
                aria-label={t.nav.menuLabel}
                aria-haspopup="menu"
                aria-expanded={mobileMenuOpen}
                onClick={() => { setMobileMenuOpen((v) => !v); setLangMenuOpen(false); }}
                className={`apple-press inline-flex size-8 shrink-0 cursor-pointer items-center justify-center rounded-full border transition-colors ${iconBtnClass}`}
              >
                <Menu aria-hidden="true" className="size-3.5" />
              </button>
              {mobileMenuOpen && (
                <div
                  role="menu"
                  aria-label={t.nav.menuLabel}
                  className={`absolute right-0 mt-2 w-40 rounded-2xl border p-1.5 backdrop-blur-2xl ${popoverClass}`}
                >
                  {navItems.map((item) => {
                    const isActive = item.end ? pathname === item.to : pathname.startsWith(item.to);
                    return (
                      <button
                        key={item.to}
                        type="button"
                        role="menuitem"
                        onClick={() => { setMobileMenuOpen(false); navigate(item.to); }}
                        className={`flex w-full cursor-pointer items-center justify-between rounded-xl px-3 py-2 text-left text-[13px] transition-colors ${
                          isActive
                            ? "bg-[#0071E3] font-medium text-white"
                            : navDark
                              ? "hover:bg-white/[0.08]"
                              : "hover:bg-black/[0.05]"
                        }`}
                      >
                        <span>{item.label}</span>
                      </button>
                    );
                  })}
                </div>
              )}
            </div>

            <div ref={langMenuRef} className="relative">
              <button
                type="button"
                aria-label={t.nav.languageLabel}
                aria-haspopup="menu"
                aria-expanded={langMenuOpen}
                onClick={() => { setLangMenuOpen((v) => !v); setMobileMenuOpen(false); }}
                className={`apple-press inline-flex h-8 shrink-0 cursor-pointer items-center gap-1.5 rounded-full border px-2.5 text-[12px] font-medium whitespace-nowrap transition-colors max-[400px]:w-8 max-[400px]:justify-center max-[400px]:px-0 ${iconBtnClass}`}
              >
                <Globe aria-hidden="true" className="size-3.5 shrink-0 opacity-75" />
                <span className="hidden min-[401px]:inline">{currentLocaleOpt.shortLabel}</span>
              </button>
              {langMenuOpen && (
                <div
                  role="menu"
                  aria-label={t.nav.languageLabel}
                  className={`absolute right-0 mt-2 max-h-[min(22rem,calc(100dvh-5rem))] w-44 overflow-y-auto overscroll-contain rounded-2xl border p-1.5 backdrop-blur-2xl ${popoverClass}`}
                >
                  {LOCALE_OPTIONS.map((opt) => {
                    const selected = opt.code === locale;
                    return (
                      <button
                        key={opt.code}
                        type="button"
                        role="menuitemradio"
                        aria-checked={selected}
                        onClick={() => { onSelectLocale(opt.code); setLangMenuOpen(false); }}
                        className={`flex w-full cursor-pointer items-center justify-between rounded-xl px-3 py-1.5 text-left text-[13px] whitespace-nowrap transition-colors ${
                          selected
                            ? "bg-[#0071E3] font-medium text-white"
                            : navDark
                              ? "hover:bg-white/[0.08]"
                              : "hover:bg-black/[0.05]"
                        }`}
                      >
                        <span>{opt.nativeName}</span>
                        {selected ? <Check aria-hidden="true" className="size-3.5 shrink-0" /> : null}
                      </button>
                    );
                  })}
                </div>
              )}
            </div>

            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="apple-press inline-flex h-8 shrink-0 items-center rounded-full bg-[#0071E3] px-3.5 text-[12px] font-medium whitespace-nowrap text-white hover:bg-[#0077ED]"
            >
              {t.nav.appStore}
            </a>
          </div>
        </div>
      </header>

      <div ref={contentRef} className="site-content flex min-h-0 flex-1 flex-col">
        <main ref={mainRef} tabIndex={-1} className={`site-main flex-1 outline-none ${isLockedLanding ? "min-h-0 overflow-y-auto" : ""}`}><Outlet /></main>

        {!isLockedLanding && (
          <footer className="shrink-0 border-t border-rail bg-(--surface-subtle) text-(--fg-muted)">
            <div className="glass-rail-shell px-5 py-10 text-[12px] leading-relaxed sm:px-8">
              <RailRivet position="top-left" />
              <RailRivet position="top-right" />
              <div className="space-y-1.5 border-b border-rail pb-5 text-(--fg-subtle)">
                <p>{t.support.footnote1}</p>
                <p>{t.support.footnote2}</p>
              </div>
              <div className="flex flex-col justify-between gap-3 pt-5 sm:flex-row sm:items-center">
                <span>{t.support.copyright}</span>
                <div className="flex flex-wrap items-center gap-x-5 gap-y-2">
                  {footerLinks.map((item) => (
                    <Link key={item.to} to={item.to} className="transition-colors hover:text-(--fg) hover:underline">{item.label}</Link>
                  ))}
                  <a href={`mailto:${CONTACT_EMAIL}`} className="transition-colors hover:text-(--fg) hover:underline">{t.support.footerContact}</a>
                </div>
              </div>
            </div>
          </footer>
        )}
      </div>
    </div>
  );
}
