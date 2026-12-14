export function observeEntrance(node: HTMLElement | null) {
  if (!node || !("IntersectionObserver" in window)) return;
  node.dataset.entry = "waiting";
  const observer = new IntersectionObserver(
    ([entry]) => {
      if (!entry) return;
      if (!entry.isIntersecting) node.dataset.entry = "waiting";
      else if (entry.intersectionRatio >= 0.35) node.dataset.entry = "visible";
    },
    { rootMargin: "-49px 0px -24px", threshold: [0, 0.35] },
  );
  observer.observe(node);
  return () => {
    observer.disconnect();
    delete node.dataset.entry;
  };
}
