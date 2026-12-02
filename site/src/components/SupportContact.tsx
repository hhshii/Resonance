import { useEffect, useRef, useState } from "react";
import { Check, Copy, Mail } from "lucide-react";
import type { SiteStrings } from "@/lib/i18n";
import { CONTACT_EMAIL } from "@/lib/showcase-data";

export function SupportContact({ labels }: { labels: SiteStrings["support"] }) {
  const [status, setStatus] = useState<"idle" | "copied" | "manual">("idle");
  const address = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (status === "manual") {
      address.current?.focus({ preventScroll: true });
      address.current?.select();
    }
    if (status === "copied") {
      const timer = window.setTimeout(() => setStatus("idle"), 1800);
      return () => window.clearTimeout(timer);
    }
  }, [status]);

  async function copyEmail() {
    if (!navigator.clipboard?.writeText) {
      setStatus("manual");
      return;
    }
    try {
      await navigator.clipboard.writeText(CONTACT_EMAIL);
      setStatus("copied");
    } catch {
      setStatus("manual");
    }
  }

  return (
    <div className="mt-10 flex flex-col justify-between gap-4 rounded-[22px] bg-white p-6 sm:flex-row sm:items-center">
      <div>
        <p className="text-[16px] font-semibold text-[#1D1D1F]">{labels.contactTitle}</p>
        <p className="mt-1 text-[13px] text-[#6E6E73]">{labels.contactSubtitle}</p>
      </div>
      <div>
        <div className="flex flex-wrap items-center gap-2.5">
          <a href={`mailto:${CONTACT_EMAIL}`} className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#0071E3] px-5 text-[13px] font-medium text-white hover:bg-[#0077ED]">
            <Mail aria-hidden="true" className="size-3.5" />{labels.emailBtn}
          </a>
          {status === "manual" ? (
            <input
              ref={address}
              aria-label={labels.copyEmail}
              readOnly
              value={CONTACT_EMAIL}
              onFocus={(event) => event.currentTarget.select()}
              className="h-10 max-w-full rounded-lg border border-black/15 px-2 text-[14px]"
            />
          ) : (
            <button type="button" onClick={copyEmail} aria-label={`${labels.copyEmail} · ${CONTACT_EMAIL}`}
              className="apple-press inline-flex h-10 items-center gap-1.5 rounded-full bg-[#F5F5F7] px-4 text-[13px] font-medium text-[#1D1D1F] hover:bg-[#E8E8ED]">
              {status === "copied" ? <Check aria-hidden="true" className="size-3.5" /> : <Copy aria-hidden="true" className="size-3.5" />}
              {status === "copied" ? labels.copied : CONTACT_EMAIL}
            </button>
          )}
        </div>
        <p role="status" className={status === "manual" ? "mt-2 text-[13px] text-[#515154]" : "sr-only"}>
          {status === "manual" ? labels.manualCopy : status === "copied" ? labels.copied : ""}
        </p>
      </div>
    </div>
  );
}
