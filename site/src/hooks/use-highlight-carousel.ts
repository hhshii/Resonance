import { useLayoutEffect, useRef, useState } from "react";

function snapOffset(rail: HTMLElement, card: HTMLElement) {
  const center = card.offsetLeft + (card.offsetWidth - rail.clientWidth) / 2;
  return Math.max(0, Math.min(center, rail.scrollWidth - rail.clientWidth));
}

export function useHighlightCarousel(reducedMotion: boolean) {
  const carouselRef = useRef<HTMLDivElement>(null);
  const toolbarRef = useRef<HTMLDivElement>(null);
  const cards = useRef<HTMLElement[]>([]);
  const destination = useRef<number | null>(null);
  const [activeSlide, setActiveSlide] = useState(0);

  useLayoutEffect(() => {
    const rail = carouselRef.current;
    if (!rail) return;
    const slides = Array.from(rail.querySelectorAll<HTMLElement>("[data-slide]"));
    cards.current = slides;

    const followScroll = () => {
      if (destination.current !== null) return;
      const left = rail.scrollLeft;
      let nearest = 0;
      let distance = Infinity;
      slides.forEach((slide, index) => {
        const delta = Math.abs(snapOffset(rail, slide) - left);
        if (delta < distance) {
          nearest = index;
          distance = delta;
        }
      });
      setActiveSlide(nearest);
    };

    const alignDestination = () => {
      const index = destination.current;
      if (index === null) return;
      const left = snapOffset(rail, slides[index]);
      if (Math.abs(rail.scrollLeft - left) > 1) rail.scrollTo({ left, behavior: "instant" });
    };
    const onScrollEnd = () => {
      // An interrupted fling can deliver its old snap after a toolbar jump.
      if (destination.current !== null) alignDestination();
      else followScroll();
    };
    const onFocusIn = (event: FocusEvent) => {
      const index = destination.current;
      if (index !== null && event.target instanceof Node && slides[index].contains(event.target)) {
        alignDestination();
      }
    };
    const interrupt = () => {
      const index = destination.current;
      if (index === null) return;
      destination.current = null;
      const left = rail.scrollLeft;
      if (Math.abs(left - snapOffset(rail, slides[index])) > 1) {
        // Cancel the outgoing smooth scroll before the browser handles the gesture.
        rail.scrollTo({ left, behavior: "instant" });
      }
      followScroll();
    };
    const events = new AbortController();
    const options = { passive: true, signal: events.signal };
    rail.addEventListener("pointerdown", interrupt, options);
    rail.addEventListener("wheel", interrupt, options);
    rail.addEventListener("keydown", interrupt, options);
    rail.addEventListener("focusin", onFocusIn, options);
    rail.addEventListener("scrollend", onScrollEnd, options);

    // The stripe crosses each card once, including during native momentum.
    const observer = new IntersectionObserver(followScroll, { root: rail, rootMargin: "0px -49.9%" });
    for (const card of slides) observer.observe(card);
    let width = rail.clientWidth;
    const resize = new ResizeObserver(() => {
      if (width === rail.clientWidth) return;
      width = rail.clientWidth;
      onScrollEnd();
    });
    resize.observe(rail);
    return () => {
      observer.disconnect();
      resize.disconnect();
      events.abort();
    };
  }, []);

  useLayoutEffect(() => {
    const focused = document.activeElement;
    const toolbar = toolbarRef.current;
    const slide = cards.current[activeSlide];
    const leavingCard = carouselRef.current?.contains(focused) && !slide?.contains(focused);
    if (toolbar && (toolbar.contains(focused) || leavingCard)) {
      // Move focus before the outgoing control becomes inert, without scrolling
      // either the document or the rail during a swipe.
      toolbar.querySelector<HTMLButtonElement>("button[aria-current]")?.focus({ preventScroll: true });
    }
    cards.current.forEach((card, index) => { card.inert = index !== activeSlide; });
  }, [activeSlide]);

  useLayoutEffect(() => {
    const rail = carouselRef.current;
    const index = destination.current;
    if (rail && index !== null && reducedMotion) {
      rail.scrollTo({ left: snapOffset(rail, cards.current[index]), behavior: "instant" });
    }
  }, [reducedMotion]);

  const scrollToSlide = (index: number) => {
    const rail = carouselRef.current;
    const card = cards.current[index];
    if (!rail || !card) return;
    destination.current = index;
    setActiveSlide(index);
    rail.scrollTo({ left: snapOffset(rail, card), behavior: reducedMotion ? "instant" : "smooth" });
  };

  return { carouselRef, toolbarRef, activeSlide, scrollToSlide };
}
