const topInset = 49;
const bottomInset = 24;
const visibleFraction = 0.7;

type Subject = {
  width: number;
  height: number;
  threshold?: number;
  observer?: IntersectionObserver;
};

const subjects = new Map<HTMLElement, Subject>();
let standardObserver: IntersectionObserver | undefined;
let resizeObserver: ResizeObserver | undefined;

function createObserver(threshold: number) {
  return new IntersectionObserver((entries, observer) => {
    for (const entry of entries) {
      const node = entry.target as HTMLElement;
      const subject = subjects.get(node);
      if (subject?.observer !== observer) continue;
      if (!entry.isIntersecting) {
        if (node.dataset.entry === "waiting") continue;
        node.dataset.entry = "waiting";
      } else if (entry.intersectionRatio >= observer.thresholds[1] && node.dataset.entry !== "visible") {
        node.dataset.entry = "visible";
      }
    }
  }, { rootMargin: `-${topInset}px 0px -${bottomInset}px`, threshold: [0, threshold] });
}

function updateThreshold(node: HTMLElement, subject: Subject) {
  const viewport = document.documentElement;
  const availableHeight = Math.max(0, viewport.clientHeight - topInset - bottomInset);
  if (!subject.width || !subject.height || !availableHeight) return;
  // At large type sizes and in landscape, 70% of a tall box may never fit.
  const threshold = visibleFraction * Math.min(1, availableHeight / subject.height)
    * Math.min(1, viewport.clientWidth / subject.width);
  if (subject.threshold === threshold) return;

  subject.observer?.unobserve(node);
  subject.threshold = threshold;
  subject.observer = threshold === visibleFraction
    ? (standardObserver ??= createObserver(threshold))
    : createObserver(threshold);
  subject.observer.observe(node);
}

function updateViewport() {
  subjects.forEach((subject, node) => updateThreshold(node, subject));
}

export function observeEntrance(node: HTMLElement | null) {
  if (!node || !("IntersectionObserver" in window) || !("ResizeObserver" in window)) return;

  if (!resizeObserver) {
    resizeObserver = new ResizeObserver((entries) => {
      for (const entry of entries) {
        const target = entry.target as HTMLElement;
        const subject = subjects.get(target);
        if (!subject) continue;
        const box = entry.borderBoxSize[0];
        subject.width = box.inlineSize;
        subject.height = box.blockSize;
        updateThreshold(target, subject);
      }
    });
    window.addEventListener("resize", updateViewport);
  }

  node.dataset.entry = "waiting";
  subjects.set(node, { width: 0, height: 0 });
  resizeObserver.observe(node, { box: "border-box" });

  return () => {
    subjects.get(node)?.observer?.unobserve(node);
    subjects.delete(node);
    resizeObserver?.unobserve(node);
    delete node.dataset.entry;
    if (!subjects.size) {
      resizeObserver?.disconnect();
      resizeObserver = undefined;
      standardObserver?.disconnect();
      standardObserver = undefined;
      window.removeEventListener("resize", updateViewport);
    }
  };
}
