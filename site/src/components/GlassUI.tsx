import {
  useEffect,
  useId,
  useRef,
  useState,
  type CSSProperties,
  type HTMLAttributes,
  type KeyboardEvent,
  type PointerEvent,
  type ReactNode,
} from "react";
import { flushSync } from "react-dom";

let sweeping = false;

export function transitionPage(origin: Element | null, change: () => void, accent: "theme" | "unlock" = "theme") {
  if (sweeping) return;
  const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
  if (reduced) {
    change();
    return;
  }

  const rect = origin?.getBoundingClientRect();
  const x = rect ? rect.left + rect.width / 2 : window.innerWidth / 2;
  const y = rect ? rect.top + rect.height / 2 : window.innerHeight / 2;
  const radius = Math.hypot(Math.max(x, window.innerWidth - x), Math.max(y, window.innerHeight - y)) + 24;
  const duration = accent === "unlock" ? 680 : 620;

  const root = document.documentElement;
  root.style.setProperty("--vt-x", `${x}px`);
  root.style.setProperty("--vt-y", `${y}px`);
  root.style.setProperty("--vt-r", `${radius}px`);
  root.style.setProperty("--vt-duration", `${duration}ms`);

  const spawnWaveRing = (fallback = false) => {
    const ring = document.createElement("div");
    ring.className = `glass-sweep-ring glass-sweep-ring--${accent}${fallback ? " glass-sweep-ring--fallback" : ""}`;
    document.body.appendChild(ring);
    return ring;
  };

  const start = document.startViewTransition?.bind(document);
  if (!start) {
    sweeping = true;
    const ring = spawnWaveRing(true);
    change();
    window.setTimeout(() => {
      ring.remove();
      sweeping = false;
    }, duration + 60);
    return;
  }

  sweeping = true;
  root.dataset.vtSwitching = "";
  let ring: HTMLDivElement | null = null;
  const vt = start(() => {
    flushSync(change);
    ring = spawnWaveRing();
  });
  vt.ready
    .then(() => {
      delete root.dataset.vtSwitching;
    })
    .catch(() => {
      delete root.dataset.vtSwitching;
    });
  vt.finished
    .catch(() => {})
    .finally(() => {
      ring?.remove();
      delete root.dataset.vtSwitching;
      sweeping = false;
    });
}

export interface GlassCardProps extends HTMLAttributes<HTMLDivElement> {
  tint?: number;
  blur?: number;
  tone?: "auto" | "dark";
}

export function GlassCard({ children, tint, blur = 3, tone = "auto", className = "", style, ...rest }: GlassCardProps) {
  const corners = /(^|\s)!?rounded-/.test(className) ? "" : "rounded-[28px]";
  const surface =
    tone === "dark"
      ? "border border-white/20 bg-[#182235]/(--glass-card-tint-dark) text-white shadow-[0_12px_32px_rgba(0,0,0,0.35)]"
      : "border border-black/[0.07] bg-white/(--glass-card-tint) text-neutral-900 shadow-[0_1px_2px_rgba(15,23,42,0.04),0_8px_24px_rgba(15,23,42,0.05)] dark:border-white/[0.18] dark:bg-[#282828]/(--glass-card-tint-dark) dark:text-white dark:shadow-[0_1px_2px_rgba(0,0,0,0.28),0_12px_32px_rgba(0,0,0,0.36)]";
  const look = {
    "--glass-card-tint": `${Math.min(1, Math.max(0, tint ?? 0.85)) * 100}%`,
    "--glass-card-tint-dark": `${Math.min(1, Math.max(0, tint ?? 0.62)) * 100}%`,
    "--glass-card-blur": `${Math.max(0, blur)}px`,
    ...style,
  } as CSSProperties;

  return (
    <div
      className={`${corners} ${surface} backdrop-blur-(--glass-card-blur) backdrop-saturate-150 ${className}`}
      style={look}
      {...rest}
    >
      {children}
    </div>
  );
}

const TAB_SIZES = {
  sm: "h-7 px-3 text-xs gap-1.5 [&_svg]:size-3.5",
  md: "h-8 px-3.5 text-[13px] gap-1.5 [&_svg]:size-4",
  lg: "h-10 px-4 text-sm gap-2 [&_svg]:size-4",
} as const;

export interface GlassTabsProps<T extends string> {
  options: readonly { value: T; label: ReactNode }[];
  value: T;
  onValueChange: (value: T) => void;
  "aria-label": string;
  size?: keyof typeof TAB_SIZES;
  className?: string;
}

export function GlassTabs<T extends string>({
  options,
  value,
  onValueChange,
  size = "md",
  className = "",
  ...aria
}: GlassTabsProps<T>) {
  const groupRef = useRef<HTMLDivElement>(null);

  function onKeyDown(event: KeyboardEvent<HTMLButtonElement>, idx: number) {
    const rtl = document.documentElement.dir === "rtl";
    const step =
      event.key === "ArrowRight" || event.key === "ArrowDown"
        ? rtl && event.key === "ArrowRight"
          ? -1
          : 1
        : event.key === "ArrowLeft" || event.key === "ArrowUp"
          ? rtl && event.key === "ArrowLeft"
            ? 1
            : -1
          : 0;
    const nextIdx =
      event.key === "Home"
        ? 0
        : event.key === "End"
          ? options.length - 1
          : step
            ? (idx + step + options.length) % options.length
            : -1;
    if (nextIdx < 0) return;
    event.preventDefault();
    onValueChange(options[nextIdx].value);
    groupRef.current?.querySelectorAll<HTMLButtonElement>('[role="radio"]')[nextIdx]?.focus();
  }

  return (
    <div
      ref={groupRef}
      role="radiogroup"
      aria-label={aria["aria-label"]}
      className={`relative isolate inline-flex items-center gap-1 rounded-full bg-black/[0.05] p-1 dark:bg-white/[0.08] ${className}`}
    >
      {options.map((opt, idx) => {
        const selected = opt.value === value;
        return (
          <button
            key={opt.value}
            type="button"
            role="radio"
            aria-checked={selected}
            tabIndex={selected ? 0 : -1}
            onClick={() => onValueChange(opt.value)}
            onKeyDown={(e) => onKeyDown(e, idx)}
            className={`relative inline-flex cursor-pointer items-center justify-center rounded-full font-semibold whitespace-nowrap outline-none select-none focus-visible:ring-2 focus-visible:ring-[#3291FF] ${TAB_SIZES[size]} ${
              selected
                ? "text-neutral-900 dark:text-white"
                : "text-neutral-500 hover:text-neutral-900 dark:text-neutral-400 dark:hover:text-white"
            }`}
          >
            {selected && (
              <span
                aria-hidden="true"
                className="glass-segment-highlight absolute inset-0 rounded-full bg-white shadow-xs dark:bg-neutral-700"
              />
            )}
            <span className="relative z-10">{opt.label}</span>
          </button>
        );
      })}
    </div>
  );
}

export interface GlassAccordionTile {
  id: string;
  q: string;
  a: string;
}

export function GlassTileAccordion({ items }: { items: readonly GlassAccordionTile[] }) {
  const baseId = useId();
  const [openId, setOpenId] = useState<string | null>(items[0]?.id ?? null);

  return (
    <div className="flex w-full flex-col">
      {items.map((item) => {
        const open = openId === item.id;
        const panelId = `${baseId}-${item.id}`;
        const triggerId = `${baseId}-btn-${item.id}`;
        return (
          <div
            key={item.id}
            data-open={open ? "" : undefined}
            data-closed={open ? undefined : ""}
            className="rounded-none border border-black/8 bg-white/60 px-5 text-neutral-900 shadow-[0_1px_2px_rgb(0_0_0/0.05)] backdrop-blur-[10px] backdrop-saturate-150 transition-[margin,border-radius] duration-300 ease-(--apple-ease) first:rounded-t-[18px] last:rounded-b-[18px] has-[+[data-open]]:rounded-b-[18px] data-[open]:my-[10px] data-[open]:rounded-[18px] sm:px-6 dark:border-white/10 dark:bg-black/60 dark:text-white [[data-closed]+&]:data-[closed]:-mt-px [[data-open]+&]:rounded-t-[18px]"
          >
            <h3 className="flex">
              <button
                id={triggerId}
                type="button"
                aria-expanded={open}
                aria-controls={panelId}
                onClick={() => setOpenId(open ? null : item.id)}
                className="group flex flex-1 cursor-pointer items-start justify-between gap-4 rounded-lg py-5 text-left text-[15px] font-semibold tracking-[-0.01em] outline-none hover:underline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#3291FF] sm:text-[17px]"
              >
                <span>{item.q}</span>
                <svg
                  aria-hidden="true"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth={2}
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  className={`pointer-events-none mt-1 size-4 shrink-0 opacity-60 transition-transform duration-200 motion-reduce:transition-none ${open ? "rotate-180" : ""}`}
                >
                  <path d="m6 9 6 6 6-6" />
                </svg>
              </button>
            </h3>
            <div
              id={panelId}
              role="region"
              aria-labelledby={triggerId}
              className={`grid transition-[grid-template-rows] duration-300 ease-(--apple-ease) motion-reduce:transition-none ${
                open ? "grid-rows-[1fr]" : "grid-rows-[0fr]"
              }`}
            >
              <div className="overflow-hidden">
                <div
                  className={`pb-5 text-[14px] leading-[1.7] text-(--fg-muted) transition-[opacity,filter] duration-300 ease-(--apple-ease) motion-reduce:transition-none ${
                    open ? "opacity-100 blur-none" : "opacity-0 blur-[2px]"
                  }`}
                >
                  {item.a}
                </div>
              </div>
            </div>
          </div>
        );
      })}
    </div>
  );
}

export interface GlassSlideToConfirmProps {
  children: string;
  successLabel?: string;
  threshold?: number;
  onConfirm: (origin: HTMLElement | null) => void | Promise<void>;
}

export function GlassSlideToConfirm({
  children,
  successLabel = "",
  threshold = 0.78,
  onConfirm,
}: GlassSlideToConfirmProps) {
  const trackRef = useRef<HTMLDivElement>(null);
  const thumbRef = useRef<HTMLSpanElement>(null);
  const dragRef = useRef<{ id: number; startX: number; max: number; rtl: boolean; current: number } | null>(null);
  const [offset, setOffset] = useState(0);
  const [dragging, setDragging] = useState(false);
  const [confirmed, setConfirmed] = useState(false);
  const [nudge, setNudge] = useState(false);
  const interacted = useRef(false);

  const getMax = () => Math.max(1, (trackRef.current?.clientWidth ?? 360) - 96);

  useEffect(() => {
    if (confirmed || window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return;
    let timer = 0;
    const interval = window.setInterval(() => {
      if (interacted.current || document.hidden) return;
      setNudge(true);
      timer = window.setTimeout(() => setNudge(false), 750);
    }, 3800);
    return () => {
      window.clearInterval(interval);
      window.clearTimeout(timer);
    };
  }, [confirmed]);

  function complete() {
    if (confirmed) return;
    interacted.current = true;
    setConfirmed(true);
    setDragging(false);
    setOffset(getMax());
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    const delay = reduced ? 0 : 320;
    window.setTimeout(() => {
      void onConfirm(thumbRef.current ?? trackRef.current);
    }, delay);
  }

  function onPointerDown(event: PointerEvent<HTMLDivElement>) {
    if (confirmed || !event.isPrimary || event.button !== 0) return;
    interacted.current = true;
    setNudge(false);
    const max = getMax();
    const rtl = document.documentElement.dir === "rtl";
    dragRef.current = { id: event.pointerId, startX: event.clientX, max, rtl, current: 0 };
    setDragging(true);
    event.currentTarget.setPointerCapture(event.pointerId);
  }

  function onPointerMove(event: PointerEvent<HTMLDivElement>) {
    const drag = dragRef.current;
    if (!drag || drag.id !== event.pointerId) return;
    const raw = (event.clientX - drag.startX) * (drag.rtl ? -1 : 1);
    const clamped =
      raw < 0
        ? -Math.min(10, Math.abs(raw) * 0.18)
        : raw > drag.max
          ? drag.max + Math.min(10, (raw - drag.max) * 0.18)
          : raw;
    drag.current = clamped;
    setOffset(clamped);
  }

  function onPointerUp(event: PointerEvent<HTMLDivElement>) {
    const drag = dragRef.current;
    if (!drag || drag.id !== event.pointerId) return;
    dragRef.current = null;
    setDragging(false);
    if (drag.current / drag.max >= threshold) complete();
    else setOffset(0);
  }

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    if (confirmed) return;
    const rtl = document.documentElement.dir === "rtl";
    if (event.key === "Enter" || event.key === " " || event.key === (rtl ? "ArrowLeft" : "ArrowRight")) {
      event.preventDefault();
      complete();
    }
  }

  const max = trackRef.current ? getMax() : 280;
  const clampedOffset = Math.max(0, Math.min(max, offset));
  const progress = confirmed ? 1 : Math.min(1, clampedOffset / max);
  const rtl = typeof document !== "undefined" && document.documentElement.dir === "rtl";
  const tx = (confirmed ? max : offset) * (rtl ? -1 : 1);

  return (
    <div
      ref={trackRef}
      role="slider"
      tabIndex={0}
      aria-label={children}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={Math.round(progress * 100)}
      aria-valuetext={confirmed ? successLabel : undefined}
      aria-disabled={confirmed || undefined}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={onPointerUp}
      onPointerCancel={onPointerUp}
      onKeyDown={onKeyDown}
      className={`relative isolate flex h-24 w-full cursor-grab touch-pan-y items-center overflow-hidden rounded-full border border-black/[0.07] bg-black/[0.055] text-[20px] font-medium whitespace-nowrap text-neutral-600 shadow-[inset_0_1px_2px_rgba(0,0,0,0.06)] backdrop-blur-md outline-none select-none transition-transform duration-300 ease-(--apple-ease) active:cursor-grabbing focus-visible:ring-2 focus-visible:ring-[#3291FF] focus-visible:ring-offset-2 aria-disabled:cursor-default dark:border-white/[0.12] dark:bg-white/[0.1] dark:text-neutral-300 ${
        dragging ? "scale-[1.015]" : ""
      }`}
    >
      <span
        aria-hidden="true"
        className={`pointer-events-none absolute inset-y-1 left-1 rounded-full rtl:right-1 rtl:left-auto ${
          dragging ? "" : "transition-[width,opacity] duration-500 ease-[cubic-bezier(0.34,1.35,0.64,1)]"
        }`}
        style={{
          width: `${88 + clampedOffset}px`,
          opacity: confirmed ? 0.24 : progress * 0.22,
          background: "linear-gradient(90deg, rgba(50,145,255,0.18), rgba(50,145,255,0.85))",
        }}
      />

      <span
        aria-hidden="true"
        className="pointer-events-none absolute inset-y-0 right-0 left-24 flex items-center justify-center overflow-hidden px-3 transition-opacity duration-200 rtl:right-24 rtl:left-0"
        style={{ opacity: confirmed ? 0 : Math.max(0, 1 - progress * 1.7) }}
      >
        <span className="glass-shimmer-text">{children}</span>
      </span>

      <span
        aria-hidden="true"
        className={`pointer-events-none absolute inset-y-0 right-24 left-6 flex items-center justify-center font-semibold text-(--fg) transition-all duration-300 ease-(--apple-ease) rtl:right-6 rtl:left-24 ${
          confirmed ? "translate-x-0 opacity-100" : "-translate-x-3 opacity-0"
        }`}
      >
        {successLabel}
      </span>

      <span
        ref={thumbRef}
        aria-hidden="true"
        className={`absolute top-1 left-1 z-10 flex size-[88px] touch-none items-center justify-center rounded-full border border-white/85 bg-white/95 text-neutral-900 shadow-[0_2px_6px_rgba(0,0,0,0.14),0_8px_20px_rgba(0,0,0,0.1)] backdrop-blur-md rtl:right-1 rtl:left-auto ${
          dragging
            ? "scale-[1.06] shadow-[0_4px_14px_rgba(0,113,227,0.22),0_10px_28px_rgba(0,0,0,0.14)]"
            : "transition-[transform,background-color,border-color,color,box-shadow] duration-500 ease-[cubic-bezier(0.34,1.35,0.64,1)]"
        } ${confirmed ? "glass-thumb-pop !border-[#3291FF] !bg-[#3291FF] !text-white !shadow-[0_6px_24px_rgba(50,145,255,0.45)]" : ""} ${
          nudge && !dragging && !confirmed ? "glass-thumb-nudge" : ""
        }`}
        style={{ transform: `translateX(${tx}px)${dragging ? " scale(1.06)" : ""}` }}
      >
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth={2.25}
          strokeLinecap="round"
          strokeLinejoin="round"
          className={`size-8 transition-transform duration-300 ease-(--apple-ease) ${rtl && !confirmed ? "rotate-180" : ""} ${
            confirmed ? "scale-105" : ""
          }`}
        >
          <path d={confirmed ? "M4.5 12.75L10.5 18.75L19.5 5.25" : "M9.5 5.5L16 12L9.5 18.5"} />
        </svg>
      </span>
      <span role="status" className="sr-only">
        {confirmed ? successLabel : ""}
      </span>
    </div>
  );
}
