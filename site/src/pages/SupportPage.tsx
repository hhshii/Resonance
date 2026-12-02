import { Reveal } from "@/components/AppleEffects";
import { FaqList } from "@/components/FaqList";
import { SupportContact } from "@/components/SupportContact";
import { useEffect } from "react";
import { STRINGS, type LocaleCode } from "@/lib/i18n";

export function SupportPage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];

  useEffect(() => {
    document.title = t.supportPageTitle;
  }, [t.supportPageTitle]);

  return (
    <div className="bg-[#F5F5F7] py-16 text-[#1D1D1F] [--entry-opacity:1] sm:py-24">
      <div className="mx-auto max-w-[820px] px-5 sm:px-6">
        <Reveal>
          <h1 className="apple-section-title text-[#1D1D1F]">{t.support.title}</h1>
          <p className="mt-3 text-[16px] text-[#6E6E73] sm:text-[18px]">{t.support.subtitle}</p>
        </Reveal>

        {/* 3-Step Quick Diagnostic Strip */}
        <div className="mt-10">
          <h2 className="text-[15px] font-semibold text-[#1D1D1F]">{t.support.quickStepsTitle}</h2>
          <ol role="list" className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-3">
            {t.support.quickSteps.map((item, idx) => (
              <li key={item.step}>
                <Reveal order={idx} className="h-full">
                  <div className="h-full rounded-[22px] bg-white p-5">
                    <div className="font-mono text-[12px] font-semibold text-[#0071E3]">{item.step}</div>
                    <h3 className="mt-2 text-[15px] font-semibold text-[#1D1D1F]">{item.title}</h3>
                    <p className="mt-1.5 text-[13px] leading-relaxed text-[#6E6E73]">{item.desc}</p>
                  </div>
                </Reveal>
              </li>
            ))}
          </ol>
        </div>

        <div className="mt-12">
          <FaqList items={t.support.faqs} />
        </div>

        {/* Contact Card */}
        <SupportContact labels={t.support} />
      </div>
    </div>
  );
}
