import { useLayoutEffect, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";
import { useMediaQuery } from "@/hooks/use-media-query";
import type { SiteStrings } from "@/lib/i18n";
import { observeEntrance } from "@/lib/observe-entrance";
import { formatHourRange, GEAR_PROFILES } from "@/lib/showcase-data";

const hourlyMinutes = GEAR_PROFILES[0].hourlyMinutes;
const maxMinutes = Math.max(1, ...hourlyMinutes);
const totalMinutes = Math.max(
  1,
  hourlyMinutes.reduce((sum, minutes) => sum + minutes, 0),
);
const initialHour = 8;
const degreesPerHour = 15;
const dialLabels = [
  { text: "00", x: 160, y: 18 },
  { text: "06", x: 304, y: 164 },
  { text: "12", x: 160, y: 310 },
  { text: "18", x: 16, y: 164 },
];

// A tap anywhere between two adjacent ticks belongs to the nearer hour.
const tickHitArea =
  "M149.56 80.68 L140.68 13.27 A148 148 0 0 1 179.32 13.27 L170.44 80.68 A80 80 0 0 0 149.56 80.68 Z";

function presentedAngle(hand: HTMLElement) {
  const matrix = new DOMMatrixReadOnly(getComputedStyle(hand).transform);
  return (Math.atan2(matrix.b, matrix.a) * 180) / Math.PI;
}

function hourAtAngle(angle: number) {
  return ((Math.round(angle / degreesPerHour) % 24) + 24) % 24;
}

function pointerAngle(x: number, y: number, centerX: number, centerY: number) {
  return (Math.atan2(x - centerX, centerY - y) * 180) / Math.PI;
}

export function CircadianDialSlide({ t }: { t: SiteStrings }) {
  const [hour, setHour] = useState(initialHour);
  const handRef = useRef<HTMLDivElement>(null);
  const drag = useRef<{
    pointerId: number;
    centerX: number;
    centerY: number;
    offset: number;
    angle: number;
  } | null>(null);
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");
  const labels = t.highlights;
  const minutes = hourlyMinutes[hour];
  const duration = minutes > 0 ? t.formatMinutes(minutes) : labels.noData;
  const share = labels.ofDay(((minutes / totalMinutes) * 100).toFixed(1));

  useLayoutEffect(() => {
    if (reducedMotion) handRef.current?.getAnimations().forEach((motion) => motion.cancel());
  }, [reducedMotion]);

  function moveTo(nextHour: number) {
    setHour(nextHour);
    const hand = handRef.current;
    if (!hand) return;
    const from = presentedAngle(hand);
    const target = nextHour * degreesPerHour;
    const distance = ((target - from + 540) % 360) - 180;
    hand.getAnimations().forEach((motion) => motion.cancel());
    hand.style.transform = `rotate(${target}deg)`;
    if (reducedMotion || Math.abs(distance) < 0.1) return;
    hand.animate(
      [{ transform: `rotate(${from}deg)` }, { transform: `rotate(${from + distance}deg)` }],
      { duration: 180 + Math.abs(distance) * 1.75, easing: "cubic-bezier(.2,.75,.25,1)" },
    );
  }

  function handleKey(event: KeyboardEvent<HTMLDivElement>) {
    let nextHour;
    switch (event.key) {
      case "ArrowRight":
      case "ArrowUp":
        nextHour = (hour + 1) % 24;
        break;
      case "ArrowLeft":
      case "ArrowDown":
        nextHour = (hour + 23) % 24;
        break;
      case "Home":
        nextHour = 0;
        break;
      case "End":
        nextHour = 23;
        break;
      default:
        return;
    }
    event.preventDefault();
    moveTo(nextHour);
  }

  function grab(event: PointerEvent<HTMLSpanElement>) {
    const hand = handRef.current;
    if (!hand || !event.isPrimary || event.button !== 0) return;
    const bounds = hand.getBoundingClientRect();
    const centerX = bounds.left + bounds.width / 2;
    const centerY = bounds.top + bounds.height / 2;
    const angle = presentedAngle(hand);
    const offset = angle - pointerAngle(event.clientX, event.clientY, centerX, centerY);
    hand.getAnimations().forEach((motion) => motion.cancel());
    hand.style.transform = `rotate(${angle}deg)`;
    setHour(hourAtAngle(angle));
    drag.current = { pointerId: event.pointerId, centerX, centerY, offset, angle };
    event.currentTarget.setPointerCapture(event.pointerId);
  }

  function scrub(event: PointerEvent<HTMLSpanElement>) {
    const gesture = drag.current;
    if (!gesture || gesture.pointerId !== event.pointerId || !handRef.current) return;
    const angle =
      pointerAngle(event.clientX, event.clientY, gesture.centerX, gesture.centerY) + gesture.offset;
    const nextHour = hourAtAngle(angle);
    if (nextHour !== hourAtAngle(gesture.angle)) setHour(nextHour);
    gesture.angle = angle;
    handRef.current.style.transform = `rotate(${angle}deg)`;
  }

  function release(event: PointerEvent<HTMLSpanElement>) {
    const gesture = drag.current;
    if (gesture?.pointerId !== event.pointerId) return;
    drag.current = null;
    moveTo(hourAtAngle(gesture.angle));
  }

  return (
    <article
      id="highlight-card-2"
      data-slide
      className="highlight-card bg-white text-[#1D1D1F]"
    >
      <div className="max-w-sm">
        <h3
          id="circadian-dial-title"
          className="text-[24px] leading-[1.16] font-semibold tracking-[-0.025em] sm:text-[32px]"
        >
          {labels.slide2Title1}
          <br />
          {labels.slide2Title2}
        </h3>
        <p className="mt-3 text-[14px] leading-relaxed text-[#6E6E73] sm:text-[15px]">
          {labels.slide2Body}
        </p>
        <div className="mt-5 flex flex-wrap gap-1.5">
          {labels.slide2Presets.map((preset) => (
            <button
              key={preset.h}
              type="button"
              aria-pressed={hour === preset.h}
              onClick={() => moveTo(preset.h)}
              className={`apple-press rounded-full px-3.5 py-1.5 text-[12px] font-medium ${
                hour === preset.h
                  ? "bg-[#1D1D1F] text-white"
                  : "bg-[#F5F5F7] text-[#1D1D1F] hover:bg-[#E8E8ED]"
              }`}
            >
              {preset.label}
            </button>
          ))}
        </div>
      </div>

      <div className="flex flex-1 items-center justify-center md:flex-none">
        <div
          ref={observeEntrance}
          data-highlight-visual
          role="slider"
          tabIndex={0}
          aria-labelledby="circadian-dial-title"
          aria-valuemin={0}
          aria-valuemax={23}
          aria-valuenow={hour}
          aria-valuetext={`${formatHourRange(hour)}, ${duration}, ${share}`}
          onKeyDown={handleKey}
          className="relative size-[240px] rounded-full outline-offset-4 focus-visible:outline-2 focus-visible:outline-[#0071E3] sm:size-[284px]"
        >
          <div className="highlight-dial-face relative size-full" aria-hidden="true">
            <svg viewBox="0 0 320 320" className="size-full overflow-visible">
              <circle cx="160" cy="160" r="86" fill="none" stroke="#E5E5EA" strokeDasharray="2 4" />
              {dialLabels.map((label) => (
                <text
                  key={label.text}
                  x={label.x}
                  y={label.y}
                  textAnchor="middle"
                  className="fill-[#86868B] font-mono text-[11px]"
                >
                  {label.text}
                </text>
              ))}
              {hourlyMinutes.map((mins, h) => {
                const ratio = mins / maxMinutes;
                const selected = h === hour;
                return (
                  <g
                    key={h}
                    data-dial-hour={h}
                    className="cursor-pointer"
                    transform={`rotate(${h * degreesPerHour} 160 160)`}
                    onPointerEnter={(event) => {
                      if (event.pointerType === "mouse" && !drag.current && hour !== h) moveTo(h);
                    }}
                    onClick={() => {
                      if (hour !== h) moveTo(h);
                    }}
                  >
                    <path d={tickHitArea} fill="transparent" />
                    <line
                      x1="160"
                      y1="72"
                      x2="160"
                      y2={72 - (mins === 0 ? 6 : 12 + ratio * 38)}
                      stroke={
                        selected
                          ? "#0071E3"
                          : mins === 0
                            ? "#E5E5EA"
                            : `rgba(0,113,227,${0.22 + ratio * 0.65})`
                      }
                      strokeWidth={selected ? 7.5 : 5.5}
                      strokeLinecap="round"
                    />
                  </g>
                );
              })}
            </svg>
            <div
              ref={handRef}
              data-dial-hand
              className="pointer-events-none absolute inset-0"
              style={{ transform: `rotate(${initialHour * degreesPerHour}deg)` }}
            >
              <span
                data-dial-grip
                onPointerDown={grab}
                onPointerMove={scrub}
                onPointerUp={release}
                onPointerCancel={release}
                onLostPointerCapture={release}
                className="pointer-events-auto absolute top-[26.25%] left-1/2 grid size-8 -translate-1/2 touch-none cursor-grab place-items-center select-none active:cursor-grabbing"
              >
                <span className="grid size-3.5 place-items-center rounded-full bg-[#FFEDD5] ring-1 ring-inset ring-[#D97706]">
                  <span className="size-1.5 rounded-full bg-[#B45309]" />
                </span>
              </span>
            </div>
          </div>
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center"
          >
            <span className="font-mono text-[11px] font-medium text-[#0071E3]">
              {formatHourRange(hour)}
            </span>
            <span className="font-num mt-0.5 text-[22px] font-semibold tracking-tight">
              {duration}
            </span>
            <span className="font-num mt-0.5 text-[11px] text-[#6E6E73]">{share}</span>
          </div>
        </div>
      </div>
    </article>
  );
}
