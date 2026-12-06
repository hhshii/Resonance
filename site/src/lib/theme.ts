import { useLayoutEffect, useState } from "react";

export type SiteTheme = "light" | "dark";

const STORAGE_KEY = "resonance-site-theme";

function readInitialTheme(): SiteTheme {
  if (typeof document === "undefined") return "light";
  const attr = document.documentElement.getAttribute("data-theme");
  if (attr === "dark" || attr === "light") return attr;
  try {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved === "dark" || saved === "light") return saved;
  } catch {
    // ignore storage errors
  }
  return window.matchMedia?.("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

const THEME_BG: Record<SiteTheme, string> = {
  light: "#fbfbfd",
  dark: "#08090a",
};

function applyThemeDom(theme: SiteTheme) {
  const root = document.documentElement;
  const color = THEME_BG[theme];
  const scheme = theme === "dark" ? "dark" : "light only";
  if (root.dataset.theme !== theme) root.dataset.theme = theme;
  root.style.colorScheme = scheme;
  root.style.backgroundColor = color;
  document.body.style.backgroundColor = color;
  document.querySelector('meta[name="theme-color"]')?.setAttribute("content", color);
  document.querySelector('meta[name="color-scheme"]')?.setAttribute("content", scheme);
  try {
    localStorage.setItem(STORAGE_KEY, theme);
  } catch {
    // The page remains usable when storage is unavailable.
  }
}

export function useSiteTheme() {
  const [theme, setTheme] = useState<SiteTheme>(readInitialTheme);

  useLayoutEffect(() => {
    applyThemeDom(theme);
  }, [theme]);

  const toggleTheme = () => {
    setTheme((current) => (current === "dark" ? "light" : "dark"));
  };

  return { theme, toggleTheme };
}
