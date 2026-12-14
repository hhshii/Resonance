import { GlassTileAccordion } from "@/components/GlassUI";
import { OpticalGrid } from "@/components/OpticalBackdrops";
import type { SiteStrings } from "@/lib/i18n";

export function FaqList({ items }: { items: SiteStrings["support"]["faqs"] }) {
  return (
    <div className="relative isolate overflow-hidden rounded-[28px] py-3 sm:py-4">
      <OpticalGrid cols={17} rows={11} cellSize={44} tone="auto" />
      <GlassTileAccordion items={items} />
    </div>
  );
}
