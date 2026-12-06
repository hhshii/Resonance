import { useEffect, useRef, useState } from "react";
import { Check, Copy, Mail } from "lucide-react";
import { OpticalGrid } from "@/components/OpticalBackdrops";
import type { SiteStrings } from "@/lib/i18n";
import { CONTACT_EMAIL } from "@/lib/showcase-data";

export function SupportContact({ labels }: { labels: SiteStrings["support"] }) {
  const [status, setStatus] = useState<"idle" | "copied" | "manual">("idle");
  const address = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (status === "manual") {
      address.current?.focus({ preventScroll: true });
      address.current?.select();
    } else if (status === "copied") {
      const timer = window.setTimeout(() => setStatus("idle"), 1800);
      return () => window.clearTimeout(timer);
    }
  }, [status]);

  async function copyEmail() {
    if (!navigator.clipboard?.writeText) return setStatus("manual");
    try {
      await navigator.clipboard.writeText(CONTACT_EMAIL);
      setStatus("copied");
    } catch {
      setStatus("manual");
    }
  }

  return (
    <div className="relative isolate mt-10 flex flex-col justify-between gap-5 overflow-hidden rounded-[26px] border border-rail bg-(--surface) p-6 sm:flex-row sm:items-center sm:p-7">
      <OpticalGrid cols={15} rows={5} cellSize={40} tone="auto" />
      <div>
        <p className="text-[16px] font-semibold text-(--fg)">{labels.contactTitle}</p>
        <p className="mt-1 text-[13px] text-(--fg-muted)">{labels.contactSubtitle}</p>
      </div>
      <div>
        <div className="flex flex-wrap items-center gap-2.5">
          <a
            href={`mailto:${CONTACT_EMAIL}`}
            className="apple-press inline-flex h-10 items-center gap-2 rounded-full bg-[#0071E3] px-5 text-[13px] font-medium text-white hover:bg-[#0077ED]"
          >
            <Mail aria-hidden="true" className="size-3.5" />
            <span>{labels.emailBtn}</span>
          </a>
          {status === "manual" ? (
            <input
              ref={address}
              aria-label={labels.copyEmail}
              readOnly
              value={CONTACT_EMAIL}
              onFocus={(event) => event.currentTarget.select()}
              className="h-10 max-w-full rounded-lg border border-rail bg-(--bg) px-2 text-[14px] text-(--fg)"
            />
          ) : (
            <button
              type="button"
              onClick={copyEmail}
              aria-label={`${labels.copyEmail} · ${CONTACT_EMAIL}`}
              className="apple-press inline-flex h-10 cursor-pointer items-center gap-2 rounded-full bg-(--surface-subtle) px-4 text-[13px] font-medium text-(--fg) ring-1 ring-black/[0.08] hover:bg-black/[0.06] dark:ring-white/[0.12] dark:hover:bg-white/[0.1]"
            >
              {status === "copied" ? <Check aria-hidden="true" className="size-3.5 text-[#10B981]" /> : <Copy aria-hidden="true" className="size-3.5 opacity-70" />}
              <span>{status === "copied" ? labels.copied : CONTACT_EMAIL}</span>
            </button>
          )}
        </div>
        <p role="status" className={status === "manual" ? "mt-2 text-[13px] text-(--fg-muted)" : "sr-only"}>
          {status === "manual" ? labels.manualCopy : status === "copied" ? labels.copied : ""}
        </p>
      </div>
    </div>
  );
}
