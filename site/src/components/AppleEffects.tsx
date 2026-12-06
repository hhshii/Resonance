import { GlassCard } from "@/components/liquid-glass/glass-card";
import type { SiteStrings } from "@/lib/i18n";
import { GEAR_PROFILES, type GearProfile } from "@/lib/showcase-data";
import { observeEntrance } from "@/lib/observe-entrance";

export function Reveal({ children, className = "", order = 0 }: { children: React.ReactNode; className?: string; order?: number }) {
  return (
    <div ref={observeEntrance} style={order ? ({ "--entry-delay": `${order * 30}ms` } as React.CSSProperties) : undefined} className={`apple-reveal ${className}`}>
      <div className="reveal-content h-full">{children}</div>
    </div>
  );
}

export function PrivacyCardsGrid({ cards, className, valClassName }: {
  cards: SiteStrings["privacy"]["cards"]; className: string; valClassName: string;
}) {
  return (
    <div className={`grid grid-cols-1 gap-3.5 sm:grid-cols-2 sm:gap-4 lg:grid-cols-4 ${className}`}>
      {cards.map((item) => (
        <GlassCard
          key={item.title}
          blur={4}
          className="flex h-full flex-col justify-between rounded-[24px] p-6"
        >
          <div className={`font-num font-semibold tracking-[-0.04em] text-(--fg) ${valClassName}`}>{item.val}</div>
          <div className="mt-5">
            <div className="text-[15px] font-semibold tracking-[-0.01em] text-(--fg)">{item.title}</div>
            <p className="mt-1.5 text-[13px] leading-relaxed text-(--fg-muted)">{item.desc}</p>
          </div>
        </GlassCard>
      ))}
    </div>
  );
}

export function GearArtwork({ gear, className }: { gear: GearProfile; className: string }) {
  return (
    <div role="img" aria-label={gear.name} className={`relative ${className}`}>
      {GEAR_PROFILES.map((profile) => (
        <img key={profile.id} src={profile.image} alt=""
          className={`pointer-events-none absolute inset-0 size-full object-contain transition-opacity duration-500 ease-(--showcase-ease) motion-reduce:transition-none ${
            profile.id === gear.id ? "opacity-100" : "opacity-0"
          }`} />
      ))}
    </div>
  );
}
