import { GlobeIcon, MoonIcon, SunIcon } from "lucide-react";
import { Link, NavLink, Outlet, useLocation } from "react-router-dom";
import { Button } from "@/components/ui/button";
import { Separator } from "@/components/ui/separator";
import { cn } from "@/lib/utils";

export type Locale = "zh" | "en";

interface SiteLayoutProps {
  locale: Locale;
  onToggleLocale: () => void;
  dark: boolean;
  onToggleDark: () => void;
}

export function SiteLayout({
  locale,
  onToggleLocale,
  dark,
  onToggleDark,
}: SiteLayoutProps) {
  const isZh = locale === "zh";
  const { pathname } = useLocation();

  const navItems = [
    { to: "/", label: isZh ? "首页" : "Overview", end: true },
    { to: "/privacy", label: isZh ? "隐私政策" : "Privacy", end: false },
    { to: "/support", label: isZh ? "技术支持" : "Support", end: false },
  ];

  return (
    <div className="flex min-h-dvh flex-col bg-background text-foreground selection:bg-info/20">
      <header className="sticky top-0 z-40 border-b bg-background/85 backdrop-blur-xl supports-backdrop-filter:bg-background/75">
        <div className="mx-auto max-w-4xl px-4 sm:px-6">
          <div className="flex h-14 items-center justify-between gap-3">
            <Link
              to="/"
              className="motion-press flex shrink-0 items-center gap-2.5 font-semibold tracking-tight text-foreground"
            >
              <img
                src="/icon.png"
                alt="Resonance"
                className="size-7 rounded-[7px] shadow-xs ring-1 ring-black/5 dark:ring-white/10"
              />
              <span className="text-[15px] leading-none">
                {isZh ? "耳机回声" : "Resonance"}
              </span>
            </Link>

            <nav
              className="hidden items-center gap-1 sm:flex"
              aria-label="Primary"
            >
              {navItems.map((item) => (
                <NavLink
                  key={item.to}
                  to={item.to}
                  end={item.end}
                  className={({ isActive }) =>
                    cn(
                      "motion-press rounded-lg px-3 py-1.5 text-sm font-medium",
                      isActive
                        ? "bg-accent text-foreground"
                        : "text-muted-foreground hover:bg-accent/60 hover:text-foreground",
                    )
                  }
                >
                  {item.label}
                </NavLink>
              ))}
            </nav>

            <div className="flex shrink-0 items-center gap-1">
              <Button
                variant="ghost"
                size="sm"
                className="motion-press"
                onClick={onToggleLocale}
                aria-label={isZh ? "Switch to English" : "切换为简体中文"}
              >
                <GlobeIcon className="size-3.5" />
                <span>{isZh ? "EN" : "中文"}</span>
              </Button>
              <Button
                variant="ghost"
                size="icon-sm"
                className="motion-press"
                onClick={onToggleDark}
                aria-label={dark ? "Switch to light mode" : "Switch to dark mode"}
              >
                {dark ? (
                  <SunIcon className="size-4" />
                ) : (
                  <MoonIcon className="size-4" />
                )}
              </Button>
            </div>
          </div>

          <nav
            className="grid grid-cols-3 gap-1 pb-2.5 sm:hidden"
            aria-label="Mobile Primary"
          >
            {navItems.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.end}
                className={({ isActive }) =>
                  cn(
                    "motion-press flex h-9 items-center justify-center rounded-lg text-[13px] font-medium",
                    isActive
                      ? "bg-accent text-foreground shadow-2xs"
                      : "bg-muted/50 text-muted-foreground",
                  )
                }
              >
                {item.label}
              </NavLink>
            ))}
          </nav>
        </div>
      </header>

      <main
        key={`${pathname}-${locale}`}
        className="motion-enter mx-auto w-full max-w-4xl flex-1 px-4 py-8 sm:px-6 sm:py-14"
      >
        <Outlet />
      </main>

      <footer className="mt-auto">
        <Separator />
        <div className="mx-auto flex max-w-4xl flex-col items-center justify-between gap-3 px-4 py-7 text-center text-xs text-muted-foreground sm:flex-row sm:px-6 sm:text-left">
          <p>
            © 2026 {isZh ? "耳机回声 · Resonance" : "Resonance"} —{" "}
            {isZh
              ? "所有健康数据仅在本机离线计算"
              : "100% on-device Apple Health analytics"}
          </p>
          <div className="flex items-center gap-4">
            <Link
              to="/privacy"
              className="transition-colors hover:text-foreground"
            >
              {isZh ? "隐私政策" : "Privacy Policy"}
            </Link>
            <Link
              to="/support"
              className="transition-colors hover:text-foreground"
            >
              {isZh ? "技术支持" : "Support"}
            </Link>
            <a
              href="mailto:sngfw123@gmail.com"
              className="transition-colors hover:text-foreground"
            >
              {isZh ? "联系开发者" : "Contact"}
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
