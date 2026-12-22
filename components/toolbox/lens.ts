import { ARC_END, ARC_RADIUS, ARC_START, BAND, BOX, BUTTON, CX, CY, polar } from './geometry'

/**
 * How Apple's Liquid Glass bends what's behind it, measured off the real material (macOS 27, the clear variant,
 * rendered over a known gradient): the backdrop is pulled inward along the edge's normal, by half the glass's
 * thickness right at the edge, easing to nothing a quarter of the way in. The curve is the same at every size once
 * both axes are divided by the thickness. Pure, so it can be tested; LensDefs.tsx turns it into SVG filters.
 */

/** [distance in from the edge, pull towards the middle], both as fractions of the glass's thickness. */
const PROFILE: readonly (readonly [number, number])[] = [
  [0, 0.51],
  [0.011, 0.44],
  [0.023, 0.385],
  [0.045, 0.305],
  [0.068, 0.26],
  [0.1, 0.18],
  [0.13, 0.14],
  [0.16, 0.11],
  [0.2, 0.045],
  [0.25, 0],
]
export const MAX_PULL = PROFILE[0][1]

/** The pull at a distance in from the edge, both as fractions of the thickness. */
export function pull(depth: number): number {
  if (depth <= 0) return MAX_PULL
  for (let i = 1; i < PROFILE.length; i++) {
    const [d1, p1] = PROFILE[i]
    if (depth < d1) {
      const [d0, p0] = PROFILE[i - 1]
      return p0 + ((p1 - p0) * (depth - d0)) / (d1 - d0)
    }
  }
  return 0
}

export type Lens = {
  /** The filter's id, for `backdrop-filter: url(#…)` in the skins. */
  id: string
  width: number
  height: number
  /** Across the glass, edge to edge. */
  thickness: number
  /** The nearest point on the shape's spine: every glass shape here is a stroke with round ends. */
  spine: (x: number, y: number) => { x: number; y: number }
}

const capsule = (id: string, width: number, height: number): Lens => ({
  id,
  width,
  height,
  thickness: width,
  spine: (_x, y) => ({ x: width / 2, y: Math.min(Math.max(y, width / 2), height - width / 2) }),
})

const START = polar(ARC_START, ARC_RADIUS, CX, CY)
const END = polar(ARC_END, ARC_RADIUS, CX, CY)

/** The time machine's band. */
const band: Lens = {
  id: 'lg-lens-meter',
  width: BOX.width,
  height: BOX.height,
  thickness: BAND,
  spine: (x, y) => {
    const dx = x - CX
    const dy = y - CY
    // 0 to 360, counter-clockwise from the right, like geometry.ts.
    const angle = ((Math.atan2(-dy, dx) * 180) / Math.PI + 360) % 360
    if (angle >= ARC_END && angle <= ARC_START) {
      const k = ARC_RADIUS / (Math.hypot(dx, dy) || 1)
      return { x: CX + dx * k, y: CY + dy * k }
    }
    return Math.hypot(x - START.x, y - START.y) < Math.hypot(x - END.x, y - END.y) ? START : END
  },
}

/** Every glass shape on the site, at its size when open (styles/toolbox.css, styles/hashnav.css). */
export const LENSES: readonly Lens[] = [
  capsule('lg-lens-button', BUTTON, BUTTON),
  capsule('lg-lens-orb', 34, 34),
  capsule('lg-lens-pill', 34, 154),
  capsule('lg-lens-nav', 34, 124),
  band,
]

/** feDisplacementMap's scale, px: the map's 0 to 1 covers a full pull either way. */
export const lensScale = (lens: Lens) => 2 * MAX_PULL * lens.thickness

/** The displacement map as RGBA bytes: red pulls along x, green along y, 0.5 leaves the backdrop where it is. */
export function lensMap(lens: Lens, density = 2): { width: number; height: number; data: Uint8ClampedArray } {
  const width = lens.width * density
  const height = lens.height * density
  const data = new Uint8ClampedArray(width * height * 4)
  for (let j = 0; j < height; j++) {
    for (let i = 0; i < width; i++) {
      const x = (i + 0.5) / density
      const y = (j + 0.5) / density
      const s = lens.spine(x, y)
      const dx = s.x - x
      const dy = s.y - y
      const out = Math.hypot(dx, dy)
      const k = out && pull(0.5 - out / lens.thickness) / (2 * MAX_PULL * out)
      const at = (j * width + i) * 4
      data[at] = 255 * (0.5 + dx * k)
      data[at + 1] = 255 * (0.5 + dy * k)
      data[at + 2] = 0
      data[at + 3] = 255
    }
  }
  return { width, height, data }
}
