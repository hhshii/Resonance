import { useEffect, useState } from "react";
import { Check, Copy, Mail, Plus } from "lucide-react";
import { Reveal } from "@/components/AppleEffects";
import { STRINGS, type LocaleCode } from "@/lib/i18n";
import { CONTACT_EMAIL } from "@/lib/showcase-data";

export function SupportPage({ locale }: { locale: LocaleCode }) {
  const t = STRINGS[locale];
  const [openFaq, setOpenFaq] = useState<string>("no-data");
  const [copiedEmail, setCopiedEmail] = useState(false);

  useEffect(() => {
    document.title = t.supportPageTitle;
  }, [t.supportPageTitle]);

  const handleCopyEmail = () => {
    navigator.clipboard?.writeText(CONTACT_EMAIL).catch(() => {});
    setCopiedEmail(true);
    window.setTimeout(() => setCopiedEmail(false), 1800);
  };

  return (
    <div className="bg-[#F5F5F7] py-16 text-[#1D1D1F] sm:py-24">
      <div className="mx-auto max-w-[820px] px-5 sm:px-6">
        <Reveal>
          <h1 className="apple-section-title text-[#1D1D1F]">{t.support.title}</h1>
          <p className="mt-3 text-[16px] text-[#6E6E73] sm:text-[18px]">{t.support.subtitle}</p>
        </Reveal>

        {/* 3-Step Quick Diagnostic Strip */}
        <div className="mt-10">
          <h2 className="text-[15px] font-semibold text-[#1D1D1F]">{t.support.quickStepsTitle}</h2>
          <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-3">
            {t.support.quickSteps.map((item, idx) => (
              <Reveal key={item.step} delayMs={idx * 60}>
                <div className="h-full rounded-[22px] bg-white p-5">
                  <div className="font-mono text-[12px] font-semibold text-[#0071E3]">
                    {item.step}
                  </div>
                  <div className="mt-2 text-[15px] font-semibold text-[#1D1D1F]">{item.title}</div>
                  <p className="mt-1.5 text-[13px] leading-relaxed text-[#6E6E73]">{item.desc}</p>
                </div>
              </Reveal>
            ))}
          </div>
        </div>

        {/* Classic Apple + -> x Accordion */}
        <div className="mt-12 divide-y divide-black/[0.09] border-t border-b border-black/[0.09]">
          {t.support.faqs.map((item) => {
            const isOpen = openFaq === item.id;
            return (
              <div key={item.id}>
                <button
                  type="button"
                  aria-expanded={isOpen}
                  onClick={() => setOpenFaq(isOpen ? "" : item.id)}
                  className="flex w-full items-center justify-between gap-6 py-5 text-left text-[16px] font-semibold tracking-[-0.01em] text-[#1D1D1F] sm:text-[18px]"
                >
                  <span>{item.q}</span>
                  <Plus
                    className={`size-5 shrink-0 text-[#6E6E73] transition-transform duration-300 ${
                      isOpen ? "rotate-45 text-[#1D1D1F]" : ""
                    }`}
                  />
                </button>
                <div
                  className={`grid transition-[grid-template-rows,opacity] duration-300 ease-out ${
                    isOpen ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"
                  }`}
                >
                  <div className="overflow-hidden">
                    <p className="pb-5 text-[14px] leading-[1.7] text-[#515154] sm:text-[15px]">
                      {item.a}
                    </p>
                  </div>
                </div>
              </div>
            );
          })}
        </div>

        {/* Contact Card */}
        <div className="mt-10 flex flex-col justify-between gap-4 rounded-[24px] bg-white p-6 sm:flex-row sm:items-center sm:p-7">
          <div>
            <div className="text-[16px] font-semibold text-[#1D1D1F]">{t.support.contactTitle}</div>
            <p className="mt-1 text-[13px] text-[#6E6E73]">{t.support.contactSubtitle}</p>
          </div>
          <div className="flex flex-wrap gap-2.5">
            <a
              href={`mailto:${CONTACT_EMAIL}`}
              className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#0071E3] px-5 text-[13px] font-medium text-white hover:bg-[#0077ED]"
            >
              <Mail className="size-3.5" />
              <span>{t.support.emailBtn}</span>
            </a>
            <button
              type="button"
              onClick={handleCopyEmail}
              className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#F5F5F7] px-4 text-[13px] font-medium text-[#1D1D1F] hover:bg-[#E8E8ED]"
            >
              {copiedEmail ? (
                <>
                  <Check className="size-3.5 text-[#0D9488]" />
                  <span>{t.support.copied}</span>
                </>
              ) : (
                <>
                  <Copy className="size-3.5 text-[#6E6E73]" />
                  <span>{CONTACT_EMAIL}</span>
                </>
              )}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
