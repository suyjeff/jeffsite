/**
 * The toolbox's fan geometry, pure so it can be tested. Both fan-outs sit on arcs around the toolbox button's
 * centre: the time machine's meter runs along one, and the swatch orbs land on another that never dips below the
 * button.
 *
 * Angles are in degrees, maths convention (0° = right, 90° = up, counter-clockwise). The arc starts low on the
 * left (y2k) and climbs clockwise over the top (liquid glass), as in the spec's sketch.
 */

/** The toolbox button's diameter (styles/toolbox.css --tb-button). */
export const BUTTON = 44
/** Centre-line radius of the arc, px from the button's centre. */
export const ARC_RADIUS = 80
/** Thickness of the meter's band. */
export const BAND = 24
/**
 * The first stop (just below level, on the left) and the last (just right of straight up), chosen so the band's
 * round ends sit flush with the button: the start cap's bottom on the button's bottom edge, the end cap's right
 * side on the button's right edge. Nothing of the meter hangs below the button or past its right side.
 */
const FLUSH = (Math.asin((BUTTON / 2 - BAND / 2) / ARC_RADIUS) * 180) / Math.PI
export const ARC_START = 180 + FLUSH
export const ARC_END = 90 - FLUSH
export const STOPS = 4
export const STEP = (ARC_START - ARC_END) / (STOPS - 1)

/** The meter's SVG box, placed so the button's centre is at (CX, CY) inside it. */
export const BOX = { left: -120, top: -120, width: 150, height: 164 } as const
export const CX = -BOX.left
export const CY = -BOX.top

const rad = (deg: number) => (deg * Math.PI) / 180
const r2 = (n: number) => Math.round(n * 100) / 100

/** Angle of stop i (0 = start). */
export const stopAngle = (i: number) => ARC_START - i * STEP

/** A point on a circle around (cx, cy), in screen coordinates (y down). */
export function polar(angle: number, radius: number, cx = 0, cy = 0): { x: number; y: number } {
  return { x: r2(cx + radius * Math.cos(rad(angle))), y: r2(cy - radius * Math.sin(rad(angle))) }
}

/**
 * The swatch orbs' arc: from level with the button on its left (180°) up to straight above it (90°), so no orb
 * ever hangs below the button. The radius leaves a gap between neighbours (4 orbs of 34px: chords of ~43px).
 */
export const FAN_START = 180
export const FAN_END = 90
export const FAN_RADIUS = 84

/** Where n orbs land relative to the button's centre, evenly along the fan's arc, left first. */
export const fanPositions = (n = STOPS, radius = FAN_RADIUS) =>
  Array.from({ length: n }, (_, i) => polar(FAN_START - (i * (FAN_START - FAN_END)) / (n - 1), radius))

/**
 * Outline of a band along the arc from angle a0 to a1 (a0 > a1, drawn clockwise), with round ends: the meter's
 * body, usable as an SVG path and as a CSS clip-path.
 */
export function bandPath(a0: number, a1: number, radius = ARC_RADIUS, width = BAND, cx = CX, cy = CY): string {
  const ro = radius + width / 2
  const ri = radius - width / 2
  const cap = width / 2
  const large = a0 - a1 > 180 ? 1 : 0
  const p = (a: number, r: number) => {
    const { x, y } = polar(a, r, cx, cy)
    return `${x} ${y}`
  }
  return [
    `M ${p(a0, ro)}`,
    `A ${ro} ${ro} 0 ${large} 1 ${p(a1, ro)}`,
    `A ${cap} ${cap} 0 0 1 ${p(a1, ri)}`,
    `A ${ri} ${ri} 0 ${large} 0 ${p(a0, ri)}`,
    `A ${cap} ${cap} 0 0 1 ${p(a0, ro)}`,
    'Z',
  ].join(' ')
}

/** The round end of a stroke of the given width at angle a, on the side before it (the start cap): a half disc. */
export function startCapPath(a: number, width: number, radius = ARC_RADIUS, cx = CX, cy = CY): string {
  const i = polar(a, radius - width / 2, cx, cy)
  const o = polar(a, radius + width / 2, cx, cy)
  return `M ${i.x} ${i.y} A ${width / 2} ${width / 2} 0 0 1 ${o.x} ${o.y} Z`
}

/** The arc's centre line from a0 to a1 (clockwise), for strokes. */
export function arcPath(a0: number, a1: number, radius = ARC_RADIUS, cx = CX, cy = CY): string {
  const s = polar(a0, radius, cx, cy)
  const e = polar(a1, radius, cx, cy)
  return `M ${s.x} ${s.y} A ${radius} ${radius} 0 ${a0 - a1 > 180 ? 1 : 0} 1 ${e.x} ${e.y}`
}

/** Length of the centre line between two angles. */
export const arcLength = (a0: number, a1: number, radius = ARC_RADIUS) => (rad(a0 - a1) * radius)

/**
 * The stop nearest a pointer at (x, y), given in the meter box's coordinates. The pointer's angle is measured
 * around the button's centre; anything past either end clamps to that end.
 */
export function stopAt(x: number, y: number, cx = CX, cy = CY): number {
  let angle = (Math.atan2(cy - y, x - cx) * 180) / Math.PI // (-180, 180]
  // The arc crosses 180°: unwrap the lower left so the arc is one continuous range.
  if (angle < -90) angle += 360
  const i = Math.round((ARC_START - angle) / STEP)
  return Math.min(STOPS - 1, Math.max(0, i))
}

/** Next stop for a key press on the meter, or null if the key isn't one the slider handles. */
export function stopForKey(key: string, current: number): number | null {
  switch (key) {
    case 'ArrowUp':
    case 'ArrowRight':
      return Math.min(STOPS - 1, current + 1)
    case 'ArrowDown':
    case 'ArrowLeft':
      return Math.max(0, current - 1)
    case 'Home':
      return 0
    case 'End':
      return STOPS - 1
    default:
      return null
  }
}
