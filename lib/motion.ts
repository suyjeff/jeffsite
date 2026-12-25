/** For animations run from script; CSS has its own media query. Only call it in the browser. */
export const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches
