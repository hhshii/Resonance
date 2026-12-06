import { useEffect } from "react";
import { FaqList } from "@/components/FaqList";
import { AcousticAtmosphere, OpticalGrid } from "@/components/OpticalBackdrops";
import { SupportContact } from "@/components/SupportContact";
import { GlassCard } from "@/components/liquid-glass/glass-card";
import { STRINGS, type LocaleCode } from "@/lib/i18n";

export function SupportPage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];
  useEffect(() => { document.title = t.supportPageTitle; }, [t.supportPageTitle]);

  return (
    <div className="relative overflow-hidden bg-(--bg) text-(--fg) [--entry-opacity:1]">
      <AcousticAtmosphere variant="light-studio" />
      <div className="glass-rail-shell px-5 py-16 sm:px-10 sm:py-24">
        <div className="mx-auto max-w-[840px]">
          <h1 className="glass-h2 text-(--fg)">{t.support.title}</h1>
          <p className="glass-lead mt-3 text-(--fg-muted)">{t.support.subtitle}</p>

          <div className="mt-10">
            <h2 className="text-[15px] font-semibold text-(--fg)">{t.support.quickStepsTitle}</h2>
            <div className="relative isolate mt-4 overflow-hidden rounded-[28px] py-2">
              <OpticalGrid cols={17} rows={7} cellSize={42} tone="auto" />
              <ol role="list" className="grid grid-cols-1 gap-3.5 sm:grid-cols-3">
                {t.support.quickSteps.map((item) => (
                  <li key={item.step}>
                    <GlassCard tint={0.78} blur={4} className="h-full rounded-[24px] p-5">
                    <div className="font-mono text-[12px] font-semibold text-(--accent)">{item.step}</div>
                    <h3 className="mt-2 text-[15px] font-semibold text-(--fg)">{item.title}</h3>
                    <p className="mt-1.5 text-[13px] leading-relaxed text-(--fg-muted)">{item.desc}</p>
                    </GlassCard>
                  </li>
                ))}
              </ol>
            </div>
          </div>

          <div className="mt-12"><FaqList items={t.support.faqs} /></div>
          <SupportContact labels={t.support} />
        </div>
      </div>
    </div>
  );
}
