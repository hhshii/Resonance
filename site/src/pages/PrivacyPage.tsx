import { useEffect } from "react";
import { Lock } from "lucide-react";
import { Reveal, SpecularCard } from "@/components/AppleEffects";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import { CONTACT_EMAIL } from "@/lib/showcase-data";

export function PrivacyPage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];

  useEffect(() => {
    document.title = t.privacyPageTitle;
  }, [t.privacyPageTitle]);

  return (
    <div className="bg-white text-[#1D1D1F]">
      {/* Dark Apple Privacy Hero Banner (compatible with /privacy & /privacy.html) */}
      <section className="bg-black py-16 text-[#F5F5F7] sm:py-24">
        <div className="mx-auto max-w-[980px] px-5 sm:px-6">
          <div className="mx-auto max-w-2xl text-center">
            <div className="mx-auto flex size-14 items-center justify-center rounded-2xl bg-[#161617] ring-1 ring-white/[0.1]">
              <Lock className="size-6 text-[#5EEAD4]" />
            </div>
            <h1 className="apple-section-title mt-6 text-white">
              {t.privacy.title1}
              <br />
              {t.privacy.title2}
            </h1>
            <p className="mx-auto mt-4 max-w-xl text-[15px] leading-relaxed text-[#A1A1A6] sm:text-[17px]">
              {t.privacy.subtitle}
            </p>
            <p className="mt-4 text-[12px] text-[#86868B]">{t.privacy.updatedNote}</p>
          </div>

          <div className="mt-12 grid grid-cols-2 gap-3 sm:gap-4 lg:grid-cols-4">
            {t.privacy.cards.map((item, idx) => (
              <Reveal key={item.title} delayMs={idx * 60}>
                <SpecularCard className="h-full rounded-[22px] bg-[#161617] p-5 ring-1 ring-white/[0.08] sm:p-6">
                  <div className="font-num text-[22px] font-semibold tracking-tight text-white sm:text-[28px]">
                    {item.val}
                  </div>
                  <div className="mt-2 text-[14px] font-medium text-[#F5F5F7]">{item.title}</div>
                  <p className="mt-1.5 text-[13px] leading-relaxed text-[#86868B]">{item.desc}</p>
                </SpecularCard>
              </Reveal>
            ))}
          </div>
        </div>
      </section>

      {/* Full Apple HealthKit Compliant Clauses */}
      <section className="bg-white py-16 sm:py-24">
        <div className="mx-auto max-w-[740px] px-5 sm:px-6">
          <div className="border-b border-black/[0.08] pb-6">
            <h2 className="text-[24px] font-semibold tracking-tight text-[#1D1D1F] sm:text-[28px]">
              {t.privacy.sheetTitle}
            </h2>
            <p className="mt-1.5 text-[13px] text-[#6E6E73]">{t.privacy.sheetUpdated}</p>
          </div>

          <div className="mt-8 space-y-8 text-[15px] leading-[1.75] text-[#515154]">
            <p>
              <strong className="text-[#1D1D1F]">{t.privacy.sheetIntroLead}</strong>
              {t.privacy.sheetIntroRest}
            </p>

            {t.privacy.clauses.map((clause) => (
              <div key={clause.title} className="space-y-2 border-t border-black/[0.06] pt-6">
                <h3 className="text-[17px] font-semibold tracking-tight text-[#1D1D1F]">
                  {clause.title}
                </h3>
                <p>{clause.body}</p>
              </div>
            ))}

            <div className="border-t border-black/[0.06] pt-6">
              <p>
                {t.privacy.contactPrefix}{" "}
                <a
                  href={`mailto:${CONTACT_EMAIL}`}
                  className="font-medium text-[#0071E3] underline underline-offset-4"
                >
                  {CONTACT_EMAIL}
                </a>
                .
              </p>
            </div>
          </div>
        </div>
      </section>
    </div>
  );
}
