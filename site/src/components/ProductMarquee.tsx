import { LivePhonePreview } from "@/components/AppleEffects";
import { observeEntrance } from "@/lib/observe-entrance";
import type { SiteStrings } from "@/lib/i18n";
import "./product-marquee.css";

export function ProductMarquee({ t }: { t: SiteStrings }) {
  return (
    <div ref={observeEntrance} className="hero-stage">
      {/* Acoustic field */}
      <div
        aria-hidden="true"
        className="hero-rings pointer-events-none absolute top-1/2 left-1/2"
      >
        <svg viewBox="0 0 640 640" className="size-full" fill="none">
          <defs>
            <radialGradient id="heroAcousticGlow" cx="50%" cy="50%" r="50%">
              <stop offset="0%" stopColor="#0071E3" stopOpacity="0.11" />
              <stop offset="58%" stopColor="#0071E3" stopOpacity="0.02" />
              <stop offset="100%" stopColor="#FFFFFF" stopOpacity="0" />
            </radialGradient>
          </defs>
          <circle cx="320" cy="320" r="310" fill="url(#heroAcousticGlow)" />
          {[158, 214, 272].map((r, i) => (
            <circle
              key={r}
              cx="320"
              cy="320"
              r={r}
              stroke="#0071E3"
              strokeWidth="1"
              strokeOpacity={0.24 - i * 0.05}
            />
          ))}
        </svg>
      </div>

      <div
        aria-hidden="true"
        className="hero-left pointer-events-none absolute"
      >
        <img
          src="/media/gear-max.png"
          alt=""
          className="w-full object-contain"
        />
      </div>

      <div className="hero-phone relative z-10">
        <LivePhonePreview t={t} />
      </div>

      <div
        aria-hidden="true"
        className="hero-right pointer-events-none absolute"
      >
        <img
          src="/media/gear-pro2.png"
          alt=""
          className="w-full object-contain"
        />
      </div>
    </div>
  );
}
