/**
 * Where each clipping sits on a clipping page's canvas. Pure, so it's tested (see __tests__/layout.test.ts) and
 * shared with scripts/clippings.ts, which sizes the web assets from `tileSize`.
 *
 * Every picture keeps 16px from its neighbours. Pictures are placed in content-file order, each one in the free
 * spot nearest the top of the canvas's middle, so a set reads as a loose cluster that grows down and outwards.
 * Side-by-side neighbours are offset vertically by STAGGER, which keeps the cluster neat but staggered. A
 * placement only depends on the pictures before it, so adding a clipping never moves the ones already there.
 */

export const GAP = 16
/** How far a picture placed beside another drops (or rises) against it. */
export const STAGGER = 24
/** Tile widths: square pictures are BASE_WIDTH wide, wide ones a little wider, tall ones a little narrower. */
export const BASE_WIDTH = 306
export const MIN_WIDTH = 280
export const MAX_WIDTH = 330
/** The enlarged picture in the focus view, and the fan-out on /thoughts (a share of the tile). */
export const FOCUS_WIDTH = 459
export const FAN_SCALE = 0.5

export type Size = { width: number; height: number }
export type Rect = { x: number; y: number; w: number; h: number }

/** The tallest a tile gets: a very tall picture (taller than about 1:2) narrows instead of growing longer. */
export const MAX_HEIGHT = 600
/** The fan-out's box: at FAN_SCALE a very tall or very wide picture is fitted inside it instead. */
export const FAN_MAX = { w: 180, h: 200 }

/**
 * A picture's size on the canvas, from its pixel size. Never wider than the picture itself, never taller than
 * MAX_HEIGHT, and at least 1px each way, so extreme aspect ratios (a thin banner, a long scroll) stay sane.
 */
export function tileSize({ width, height }: Size): { w: number; h: number } {
  const aspect = Math.max(width, 1) / Math.max(height, 1)
  let w = Math.min(width, Math.round(Math.min(MAX_WIDTH, Math.max(MIN_WIDTH, BASE_WIDTH * aspect ** 0.22))))
  if (w / aspect > MAX_HEIGHT) w = Math.round(MAX_HEIGHT * aspect)
  w = Math.max(1, w)
  return { w, h: Math.max(1, Math.round(w / aspect)) }
}

/** A picture's size in the /thoughts fan-out: FAN_SCALE of its tile, fitted inside FAN_MAX. */
export function fanSize(size: Size): { w: number; h: number } {
  const { w, h } = tileSize(size)
  const k = Math.min(FAN_SCALE, FAN_MAX.w / w, FAN_MAX.h / h)
  return { w: Math.max(1, Math.round(w * k)), h: Math.max(1, Math.round(h * k)) }
}

/**
 * Sideways stretch of the distance cost: above 1, the two columns either side of the centre line fill down
 * (as in the Figma frame) before outer columns open, from the top, so a big set becomes a wide field.
 */
const WIDE_COST = 1.6

const overlaps = (a: Rect, b: Rect) =>
  a.x < b.x + b.w + GAP && b.x < a.x + a.w + GAP && a.y < b.y + b.h + GAP && b.y < a.y + a.h + GAP

/**
 * Lay out tiles of the given sizes. x is measured from the canvas's centre line, y from its top (never above 0).
 * The first tile sits just right of the centre line, at the top.
 */
export function packClippings(sizes: { w: number; h: number }[]): Rect[] {
  const placed: Rect[] = []
  for (const { w, h } of sizes) {
    if (!placed.length) {
      placed.push({ x: GAP / 2, y: 0, w, h })
      continue
    }
    const candidates: Rect[] = []
    for (const p of placed) {
      const right = p.x + p.w + GAP
      const left = p.x - GAP - w
      for (const dy of [STAGGER, -STAGGER]) {
        candidates.push({ x: right, y: p.y + dy, w, h }, { x: left, y: p.y + dy, w, h })
      }
      const below = p.y + p.h + GAP
      candidates.push({ x: p.x, y: below, w, h }, { x: p.x + p.w - w, y: below, w, h })
    }
    let best: Rect | null = null
    let bestCost = Infinity
    for (const c of candidates) {
      if (c.y < 0 || placed.some((p) => overlaps(c, p))) continue
      const cx = (c.x + c.w / 2) * WIDE_COST
      const cy = c.y + c.h / 2
      const cost = cx * cx + cy * cy
      // Strictly better only, so ties keep the earlier candidate and the result is deterministic.
      if (cost < bestCost - 1e-6) {
        best = c
        bestCost = cost
      }
    }
    placed.push(best!)
  }
  return placed
}

/** The smallest box around the rects (all zero when there are none). */
export function bounds(rects: Rect[]) {
  if (!rects.length) return { minX: 0, maxX: 0, minY: 0, maxY: 0 }
  return {
    minX: Math.min(...rects.map((r) => r.x)),
    maxX: Math.max(...rects.map((r) => r.x + r.w)),
    minY: Math.min(...rects.map((r) => r.y)),
    maxY: Math.max(...rects.map((r) => r.y + r.h)),
  }
}

/**
 * Keep a pan offset inside the canvas. A cluster smaller than the view can be moved around anywhere inside it
 * (`pad` from the edges); a bigger one can be panned until its far edge comes `pad` inside the view. The top
 * never pans below where the canvas began unless the whole cluster fits. `view` is the canvas's size; the plane's
 * origin sits at the view's horizontal centre and its top edge.
 */
export function clampPan(
  pan: { x: number; y: number },
  box: ReturnType<typeof bounds>,
  view: { width: number; height: number },
  pad = 40,
) {
  const half = view.width / 2
  // a: the cluster's right edge at the view's right (less pad); b: its left edge at the view's left.
  const a = half - pad - box.maxX
  const b = -half + pad - box.minX
  // c: where it started; d: its bottom edge at the view's bottom.
  const c = 0
  const d = view.height - pad - box.maxY
  const within = (v: number, p: number, q: number) => Math.min(Math.max(p, q), Math.max(Math.min(p, q), v))
  return { x: within(pan.x, a, b), y: within(pan.y, c, d) }
}

/**
 * Whether a laid-out set fits one frame, so the canvas can sit still instead of panning: the cluster is no wider
 * than the canvas and no taller than the screen (the page scrolls for the rest). `box` is the cluster's bounds,
 * `view` the canvas's width and the window's height.
 */
export function fitsFrame(box: ReturnType<typeof bounds>, view: { width: number; height: number }): boolean {
  return box.maxX - box.minX <= view.width && box.maxY - box.minY <= view.height
}

/**
 * Where a cluster that fits sits across the canvas: where it was laid out (x 0), nudged in just enough to keep
 * `pad` from either edge, or less when the room is tighter than that. `width` is the canvas's.
 */
export function restingX(box: ReturnType<typeof bounds>, width: number, pad = 40): number {
  const half = width / 2
  const p = Math.max(0, Math.min(pad, (width - (box.maxX - box.minX)) / 2))
  return Math.min(Math.max(0, -half + p - box.minX), half - p - box.maxX)
}

/** "Sunday, December 20th, 2026" from "2026-12-20", read as a calendar date (no time zone shift). */
export function formatAdded(iso: string): string {
  const [y, m, d] = iso.split('-').map(Number)
  const date = new Date(y, m - 1, d)
  const weekday = date.toLocaleDateString('en-US', { weekday: 'long' })
  const month = date.toLocaleDateString('en-US', { month: 'long' })
  const tens = d % 100
  const suffix = tens >= 11 && tens <= 13 ? 'th' : ({ 1: 'st', 2: 'nd', 3: 'rd' } as Record<number, string>)[d % 10] ?? 'th'
  return `${weekday}, ${month} ${d}${suffix}, ${y}`
}
