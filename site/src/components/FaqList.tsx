import { useId, useState } from "react";
import { Reveal } from "@/components/AppleEffects";
import type { SiteStrings } from "@/lib/i18n";
import "./faq.css";

export function FaqList({ items, revealOnScroll = false }: {
  items: SiteStrings["support"]["faqs"];
  revealOnScroll?: boolean;
}) {
  const prefix = useId();
  const [openId, setOpenId] = useState("no-data");
  const Row = revealOnScroll ? Reveal : "div";
  return (
    <div className="divide-y divide-black/[0.09] border-y border-black/[0.09]">
      {items.map((item) => {
        const open = openId === item.id;
        const answerId = `${prefix}-${item.id}`;
        return (
          <Row key={item.id}>
            <button
              type="button"
              id={`${answerId}-button`}
              aria-expanded={open}
              aria-controls={answerId}
              onClick={() => setOpenId(open ? "" : item.id)}
              className="faq-question flex w-full items-center justify-between gap-6 py-5 text-left text-[16px] font-semibold tracking-[-0.01em] text-[#1D1D1F] sm:text-[18px]"
            >
              <span>{item.q}</span>
              <span aria-hidden="true" className="faq-mark" />
            </button>
            <div
              id={answerId}
              role="region"
              aria-labelledby={`${answerId}-button`}
              inert={!open}
              className="faq-answer"
            >
              <div className="min-h-0 overflow-hidden">
                <p className="pb-5 text-[14px] leading-[1.7] text-[#515154]">{item.a}</p>
              </div>
            </div>
          </Row>
        );
      })}
    </div>
  );
}
