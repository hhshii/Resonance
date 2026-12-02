import type { KeyboardEvent, ReactNode } from "react";
import { useHighlightCarousel } from "@/hooks/use-highlight-carousel";
import { useMediaQuery } from "@/hooks/use-media-query";
import type { SiteStrings } from "@/lib/i18n";
import "./highlight-carousel.css";

export function HighlightCarousel({ children, labels }: {
  children: ReactNode;
  labels: SiteStrings["highlights"];
}) {
  const reducedMotion = useMediaQuery("(prefers-reduced-motion: reduce)");
  const { carouselRef, toolbarRef, activeSlide, scrollToSlide } = useHighlightCarousel(reducedMotion);

  function navigate(event: KeyboardEvent<HTMLButtonElement>, index: number) {
    const last = labels.features.length - 1;
    let next: number;
    switch (event.key) {
      case "ArrowLeft": next = Math.max(0, index - 1); break;
      case "ArrowRight": next = Math.min(last, index + 1); break;
      case "Home": next = 0; break;
      case "End": next = last; break;
      default: return;
    }
    event.preventDefault();
    const buttons = event.currentTarget.parentElement?.querySelectorAll("button");
    buttons?.[next].focus({ preventScroll: true });
    scrollToSlide(next);
  }

  return (
    <>
      <div ref={toolbarRef} className="highlight-navigation" role="toolbar" aria-label={labels.title}>
        {labels.features.map((label, index) => (
          <button
            key={index}
            type="button"
            aria-controls={`highlight-card-${index + 1}`}
            aria-current={activeSlide === index ? "true" : undefined}
            tabIndex={activeSlide === index ? 0 : -1}
            onClick={() => scrollToSlide(index)}
            onKeyDown={(event) => navigate(event, index)}
          >
            {label}
          </button>
        ))}
      </div>
      <div ref={carouselRef} id="highlight-cards" className="apple-carousel highlight-rail">
        {children}
      </div>
    </>
  );
}
