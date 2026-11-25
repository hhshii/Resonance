import { GlobeIcon, MoonIcon, SunIcon } from "lucide-react";
import { Link, NavLink, Outlet } from "react-router-dom";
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

  const navItems = [
    { to: "/", label: isZh ? "首页" : "Overview", end: true },
    { to: "/privacy", label: isZh ? "隐私政策" : "Privacy", end: false },
    { to: "/support", label: isZh ? "技术支持" : "Support", end: false },
  ];

  return (
    <div className="min-h-dvh bg-background text-foreground flex flex-col">
      <header className="sticky top-0 z-40 border-b bg-background/80 backdrop-blur-xl">
        <div className="mx-auto flex h-14 max-w-5xl items-center justify-between gap-4 px-4 sm:px-6">
          <Link
            to="/"
            className="flex items-center gap-2.5 font-semibold tracking-tight text-foreground"
          >
            <img
              src="/icon.png"
              alt="Resonance"
              className="size-7 rounded-[7px] shadow-xs"
            />
            <span className="text-sm sm:text-base">
              {isZh ? "耳机回声" : "Resonance"}
            </span>
          </Link>

          <nav className="flex items-center gap-1" aria-label="Primary">
            {navItems.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.end}
                className={({ isActive }) =>
                  cn(
                    "rounded-md px-2.5 py-1.5 text-sm font-medium transition-colors",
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

          <div className="flex items-center gap-1.5">
            <Button
              variant="ghost"
              size="sm"
              onClick={onToggleLocale}
              aria-label="Switch language"
            >
              <GlobeIcon className="size-3.5" />
              <span>{isZh ? "EN" : "中文"}</span>
            </Button>
            <Button
              variant="ghost"
              size="icon-sm"
              onClick={onToggleDark}
              aria-label={dark ? "Switch to light mode" : "Switch to dark mode"}
            >
              {dark ? <SunIcon className="size-4" /> : <MoonIcon className="size-4" />}
            </Button>
          </div>
        </div>
      </header>

      <main className="mx-auto w-full max-w-5xl flex-1 px-4 py-10 sm:px-6 sm:py-14">
        <Outlet />
      </main>

      <footer className="mt-auto">
        <Separator />
        <div className="mx-auto flex max-w-5xl flex-col items-center justify-between gap-3 px-4 py-8 text-xs text-muted-foreground sm:flex-row sm:px-6">
          <p>
            © 2026 {isZh ? "耳机回声 · Resonance" : "Resonance"} —{" "}
            {isZh ? "所有健康数据仅在本机离线计算" : "100% on-device Apple Health analytics"}
          </p>
          <div className="flex items-center gap-4">
            <Link to="/privacy" className="hover:text-foreground transition-colors">
              {isZh ? "隐私政策" : "Privacy Policy"}
            </Link>
            <Link to="/support" className="hover:text-foreground transition-colors">
              {isZh ? "技术支持" : "Support"}
            </Link>
            <a
              href="mailto:sngfw123@gmail.com"
              className="hover:text-foreground transition-colors"
            >
              {isZh ? "联系开发者" : "Contact"}
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
