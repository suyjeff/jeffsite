/**
 * Where each clipping sits on a clipping page's canvas. Pure, so it's tested (see __tests__/layout.test.ts) and
 * shared with scripts/clippings.ts, which sizes the web assets from `tileSize`.
 *
 * Two columns, either side of the canvas's centre line, 16px between pictures. Pictures are placed in content-file
 * order, each one at the bottom of the shorter column, so a set only ever grows down and the page scrolls. The left
 * column starts STAGGER lower, which keeps the pair staggered. A placement only depends on the pictures before it,
 * so adding a clipping never moves the ones already there.
 */

export const GAP = 16
/** How much lower the left column starts than the right one. */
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
 * Lay out tiles of the given sizes. x is measured from the canvas's centre line, y from its top. Both columns hug
 * the centre line, so pictures of different widths leave their ragged edge on the outside.
 */
export function packClippings(sizes: { w: number; h: number }[]): Rect[] {
  // Where the next picture in each column goes.
  let right = 0
  let left = STAGGER
  return sizes.map(({ w, h }) => {
    if (right <= left) {
      const rect = { x: GAP / 2, y: right, w, h }
      right += h + GAP
      return rect
    }
    const rect = { x: -GAP / 2 - w, y: left, w, h }
    left += h + GAP
    return rect
  })
}

/** How far down the lowest picture reaches (0 when there are none). */
export function packedHeight(rects: Rect[]): number {
  return Math.max(0, ...rects.map((r) => r.y + r.h))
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
