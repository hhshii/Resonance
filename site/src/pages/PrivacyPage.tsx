import { useEffect } from "react";
import { Lock } from "lucide-react";
import { PrivacyCardsGrid } from "@/components/AppleEffects";
import { AcousticAtmosphere, OpticalGrid, RailRivet } from "@/components/OpticalBackdrops";
import { GlassCard } from "@/components/liquid-glass/glass-card";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import { CONTACT_EMAIL } from "@/lib/showcase-data";

export function PrivacyPage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];
  useEffect(() => { document.title = t.privacyPageTitle; }, [t.privacyPageTitle]);

  return (
    <div className="bg-(--bg) text-(--fg)">
      <section className="relative overflow-hidden border-b border-rail bg-(--surface-subtle) text-(--fg) dark:bg-[#06080D]">
        <AcousticAtmosphere variant="dark-privacy" />
        <div className="glass-rail-shell px-5 py-16 sm:px-10 sm:py-24 lg:px-12">
          <RailRivet position="bottom-left" />
          <RailRivet position="bottom-right" />
          <OpticalGrid cols={21} rows={11} cellSize={44} tone="auto" className="opacity-70" />
          <div className="relative z-10 mx-auto max-w-2xl text-center">
            <GlassCard blur={4} className="mx-auto flex size-14 items-center justify-center rounded-2xl">
              <Lock className="size-6 text-[#0D9488] dark:text-[#5EEAD4]" />
            </GlassCard>
            <h1 className="glass-h2 mt-6 text-(--fg)">
              {t.privacy.title1}<br />{t.privacy.title2}
            </h1>
            <p className="glass-lead mx-auto mt-4 max-w-xl text-(--fg-muted)">
              {t.privacy.subtitle}
            </p>
            <p className="mt-4 font-mono text-[12px] text-(--fg-subtle)">{t.privacy.updatedNote}</p>
          </div>

          <PrivacyCardsGrid cards={t.privacy.cards} className="relative z-10 mt-12" valClassName="text-[32px] leading-none sm:text-[40px]" />
        </div>
      </section>

      <section className="bg-(--bg)">
        <div className="glass-rail-shell px-5 py-16 sm:px-10 sm:py-24">
          <div className="mx-auto max-w-[740px]">
            <div className="border-b border-rail pb-6">
              <h2 className="text-[24px] font-semibold tracking-tight text-(--fg) sm:text-[28px]">{t.privacy.sheetTitle}</h2>
              <p className="mt-1.5 font-mono text-[13px] text-(--fg-muted)">{t.privacy.sheetUpdated}</p>
            </div>

            <div className="mt-8 space-y-8 text-[15px] leading-[1.75] text-(--fg-muted)">
              <p><strong className="text-(--fg)">{t.privacy.sheetIntroLead}</strong>{t.privacy.sheetIntroRest}</p>

              {t.privacy.clauses.map((clause) => (
                <div key={clause.title} className="space-y-2 border-t border-rail pt-6">
                  <h3 className="text-[17px] font-semibold tracking-tight text-(--fg)">{clause.title}</h3>
                  <p>{clause.body}</p>
                </div>
              ))}

              <div className="border-t border-rail pt-6">
                <p>
                  {t.privacy.contactPrefix}{" "}
                  <a href={`mailto:${CONTACT_EMAIL}`} className="font-medium text-(--accent) underline underline-offset-4">
                    {CONTACT_EMAIL}
                  </a>
                  .
                </p>
              </div>
            </div>
          </div>
        </div>
      </section>
    </div>
  );
}
