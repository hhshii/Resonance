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

export function transitionPage(origin: Element | null, change: () => void) {
  const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
  const start = document.startViewTransition?.bind(document);
  if (!start || reduced) {
    change();
    return;
  }
  const rect = origin?.getBoundingClientRect();
  const x = rect ? rect.left + rect.width / 2 : window.innerWidth / 2;
  const y = rect ? rect.top + rect.height / 2 : window.innerHeight / 2;
  const radius = Math.hypot(Math.max(x, window.innerWidth - x), Math.max(y, window.innerHeight - y));
  const vt = start(() => {
    flushSync(change);
  });
  vt.ready
    .then(() => {
      document.documentElement.animate(
        { clipPath: [`circle(0px at ${x}px ${y}px)`, `circle(${radius}px at ${x}px ${y}px)`] },
        { duration: 480, easing: "cubic-bezier(0.22, 1, 0.36, 1)", pseudoElement: "::view-transition-new(root)" },
      );
    })
    .catch(() => {});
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
  onConfirm: () => void | Promise<void>;
}

export function GlassSlideToConfirm({
  children,
  successLabel = "",
  threshold = 0.85,
  onConfirm,
}: GlassSlideToConfirmProps) {
  const trackRef = useRef<HTMLDivElement>(null);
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
      timer = window.setTimeout(() => setNudge(false), 620);
    }, 4200);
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
    void onConfirm();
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
    const clamped = Math.max(0, Math.min(drag.max, (event.clientX - drag.startX) * (drag.rtl ? -1 : 1)));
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
  const progress = confirmed ? 1 : Math.min(1, offset / max);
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
      className="relative isolate flex h-24 w-full cursor-grab touch-pan-y items-center rounded-full border border-black/[0.06] bg-black/[0.06] text-[20px] font-medium whitespace-nowrap text-neutral-600 shadow-[inset_0_1px_2px_rgba(0,0,0,0.06)] backdrop-blur-md outline-none select-none active:cursor-grabbing focus-visible:ring-2 focus-visible:ring-[#3291FF] focus-visible:ring-offset-2 aria-disabled:cursor-default dark:border-white/[0.1] dark:bg-white/[0.1] dark:text-neutral-300"
    >
      <span
        aria-hidden="true"
        className="pointer-events-none absolute inset-y-0 right-0 left-24 flex items-center justify-center overflow-hidden px-3 transition-opacity duration-200 rtl:right-24 rtl:left-0"
        style={{ opacity: Math.max(0, 1 - progress * 1.8) }}
      >
        <span className="glass-shimmer-text">{children}</span>
      </span>

      <span
        aria-hidden="true"
        className={`absolute top-1 left-1 z-10 flex size-[88px] touch-none items-center justify-center rounded-full border border-white/80 bg-white/95 text-neutral-900 shadow-[0_2px_6px_rgba(0,0,0,0.14),0_6px_18px_rgba(0,0,0,0.1)] backdrop-blur-md rtl:right-1 rtl:left-auto ${
          dragging ? "" : "transition-transform duration-400 ease-(--apple-ease)"
        } ${confirmed ? "!border-[#3291FF] !bg-[#3291FF] !text-white" : ""}`}
        style={{ transform: `translateX(${nudge && !dragging && !confirmed ? (rtl ? -14 : 14) : tx}px)` }}
      >
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth={2.25}
          strokeLinecap="round"
          strokeLinejoin="round"
          className={`size-8 ${rtl && !confirmed ? "rotate-180" : ""}`}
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
