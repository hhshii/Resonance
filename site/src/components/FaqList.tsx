import { OpticalGrid } from "@/components/OpticalBackdrops";
import {
  GlassAccordion,
  GlassAccordionContent,
  GlassAccordionItem,
  GlassAccordionTrigger,
} from "@/components/liquid-glass/glass-accordion";
import type { SiteStrings } from "@/lib/i18n";

export function FaqList({ items }: {
  items: SiteStrings["support"]["faqs"];
  revealOnScroll?: boolean;
}) {
  const defaultOpen = items[0] ? [items[0].id] : [];

  return (
    <div className="relative isolate overflow-hidden rounded-[28px] py-3 sm:py-4">
      <OpticalGrid cols={17} rows={11} cellSize={44} tone="auto" />
      <GlassAccordion
        variant="tiles"
        defaultValue={defaultOpen}
        keepMounted
        className="w-full"
      >
        {items.map((item) => (
          <GlassAccordionItem key={item.id} value={item.id} className="px-5 sm:px-6">
            <GlassAccordionTrigger className="py-5 text-left text-[15px] font-semibold tracking-[-0.01em] sm:text-[17px]">
              {item.q}
            </GlassAccordionTrigger>
            <GlassAccordionContent className="pb-5 text-[14px] leading-[1.7] text-(--fg-muted)">
              {item.a}
            </GlassAccordionContent>
          </GlassAccordionItem>
        ))}
      </GlassAccordion>
    </div>
  );
}
