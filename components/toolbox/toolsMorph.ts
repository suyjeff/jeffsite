import { TOOLBOX_ICONS } from './icons'

/**
 * Geometry for the toolbox button's morph between Heroicons 20/solid wrench-screwdriver and x-mark.
 *
 * The tools are already a cross: the wrench lies along "/" and the screwdriver along "\". So each part travels to
 * the X's bar on its own diagonal: the wrench's outline settles into the "/" bar (the hole in its head closes as it
 * goes), the screwdriver's handle into the lower half of the "\" bar and its tip into the upper half. Every outline
 * is resampled into the same number of points as its target, wound the same way and started at the closest point,
 * and the points are interpolated in a straight line.
 *
 * Both ends are the exact Heroicons paths, drawn as CSS `clip-path: path()` in the icon's 20px box. The X is drawn
 * 1.2× about the centre, as before (its 20/solid paths only fill the middle of their box, so it's shown as if in a
 * 24px box to sit optically level with the full-bleed tools). In between, the polygons fill nonzero, so the bars
 * union where they cross and the closing hole (wound the other way) still cuts.
 */

type Pt = [number, number]
type Cmd = { c: 'M' | 'L' | 'C' | 'A' | 'Z'; v: number[] }

/** SVG path data → absolute M / L / C / A / Z commands. */
export function parsePath(d: string): Cmd[] {
  const tokens = d.match(/[a-zA-Z]|-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/g) ?? []
  const out: Cmd[] = []
  let i = 0
  let cmd = ''
  let x = 0
  let y = 0
  let sx = 0
  let sy = 0
  let lastC: Pt | null = null
  const num = () => parseFloat(tokens[i++])
  while (i < tokens.length) {
    if (/[a-zA-Z]/.test(tokens[i])) cmd = tokens[i++]
    const rel = cmd === cmd.toLowerCase()
    const ox = rel ? x : 0
    const oy = rel ? y : 0
    const C = cmd.toUpperCase()
    let ctrl: Pt | null = null
    if (C === 'Z') {
      out.push({ c: 'Z', v: [] })
      x = sx
      y = sy
    } else if (C === 'M') {
      x = ox + num()
      y = oy + num()
      sx = x
      sy = y
      out.push({ c: 'M', v: [x, y] })
      cmd = rel ? 'l' : 'L'
    } else if (C === 'L' || C === 'H' || C === 'V') {
      if (C !== 'V') x = (C === 'H' ? (rel ? x : 0) : ox) + num()
      if (C !== 'H') y = (C === 'V' ? (rel ? y : 0) : oy) + num()
      out.push({ c: 'L', v: [x, y] })
    } else if (C === 'C' || C === 'S') {
      const c1: Pt = C === 'C' ? [ox + num(), oy + num()] : lastC ? [2 * x - lastC[0], 2 * y - lastC[1]] : [x, y]
      const c2: Pt = [ox + num(), oy + num()]
      x = ox + num()
      y = oy + num()
      out.push({ c: 'C', v: [...c1, ...c2, x, y] })
      ctrl = c2
    } else if (C === 'A') {
      const v = [num(), num(), num(), num(), num()]
      x = ox + num()
      y = oy + num()
      out.push({ c: 'A', v: [...v, x, y] })
    } else {
      throw new Error(`Unsupported path command ${cmd}`)
    }
    lastC = ctrl
    // A bare Z takes no numbers: don't loop on it.
    if (C === 'Z' && i < tokens.length && !/[a-zA-Z]/.test(tokens[i])) throw new Error('Numbers after Z')
  }
  return out
}

const r3 = (n: number) => String(Math.round(n * 1000) / 1000)

/** Absolute commands back to path data, scaled by k about (cx, cy). Arcs keep their flags and rotation. */
export function serialize(cmds: Cmd[], k = 1, cx = 0, cy = 0): string {
  const px = (n: number) => r3(cx + (n - cx) * k)
  const py = (n: number) => r3(cy + (n - cy) * k)
  return cmds
    .map(({ c, v }) => {
      if (c === 'Z') return 'Z'
      if (c === 'A') return `A${r3(v[0] * k)} ${r3(v[1] * k)} ${v[2]} ${v[3]} ${v[4]} ${px(v[5])} ${py(v[6])}`
      const pts: string[] = []
      for (let j = 0; j < v.length; j += 2) pts.push(`${px(v[j])} ${py(v[j + 1])}`)
      return c + pts.join(' ')
    })
    .join('')
}

/** Points along an SVG arc (endpoint parameterisation, SVG 1.1 F.6.5). */
function arcPoints(x1: number, y1: number, v: number[], steps: number): Pt[] {
  let [rx, ry] = [Math.abs(v[0]), Math.abs(v[1])]
  const phi = (v[2] * Math.PI) / 180
  const [fa, fs, x2, y2] = [v[3], v[4], v[5], v[6]]
  if (!rx || !ry) return [[x2, y2]]
  const cos = Math.cos(phi)
  const sin = Math.sin(phi)
  const dx = (x1 - x2) / 2
  const dy = (y1 - y2) / 2
  const x1p = cos * dx + sin * dy
  const y1p = -sin * dx + cos * dy
  const lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
  if (lam > 1) {
    rx *= Math.sqrt(lam)
    ry *= Math.sqrt(lam)
  }
  const num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
  const den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
  const co = (fa === fs ? -1 : 1) * Math.sqrt(Math.max(0, num / den))
  const cxp = (co * rx * y1p) / ry
  const cyp = (-co * ry * x1p) / rx
  const cx = cos * cxp - sin * cyp + (x1 + x2) / 2
  const cy = sin * cxp + cos * cyp + (y1 + y2) / 2
  const ang = (ux: number, uy: number, vx: number, vy: number) => Math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
  const t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
  let dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
  if (!fs && dt > 0) dt -= 2 * Math.PI
  if (fs && dt < 0) dt += 2 * Math.PI
  const pts: Pt[] = []
  for (let s = 1; s <= steps; s++) {
    const t = t1 + (dt * s) / steps
    pts.push([cx + rx * Math.cos(t) * cos - ry * Math.sin(t) * sin, cy + rx * Math.cos(t) * sin + ry * Math.sin(t) * cos])
  }
  return pts
}

/** Each subpath as a closed polyline. */
export function flatten(cmds: Cmd[], steps = 24): Pt[][] {
  const rings: Pt[][] = []
  let ring: Pt[] = []
  let cur: Pt = [0, 0]
  for (const { c, v } of cmds) {
    if (c === 'M') {
      if (ring.length > 2) rings.push(ring)
      ring = [[v[0], v[1]]]
      cur = [v[0], v[1]]
    } else if (c === 'L') {
      ring.push([v[0], v[1]])
      cur = [v[0], v[1]]
    } else if (c === 'C') {
      const [x0, y0] = cur
      for (let s = 1; s <= steps; s++) {
        const t = s / steps
        const u = 1 - t
        ring.push([
          u * u * u * x0 + 3 * u * u * t * v[0] + 3 * u * t * t * v[2] + t * t * t * v[4],
          u * u * u * y0 + 3 * u * u * t * v[1] + 3 * u * t * t * v[3] + t * t * t * v[5],
        ])
      }
      cur = [v[4], v[5]]
    } else if (c === 'A') {
      ring.push(...arcPoints(cur[0], cur[1], v, steps))
      cur = [v[5], v[6]]
    } else if (c === 'Z') {
      if (ring.length > 2) rings.push(ring)
      cur = ring[0] ?? cur
      ring = []
    }
  }
  if (ring.length > 2) rings.push(ring)
  return rings
}

/** Signed area: positive for clockwise on screen (y down). */
export function area(ring: Pt[]): number {
  let a = 0
  for (let i = 0; i < ring.length; i++) {
    const [x1, y1] = ring[i]
    const [x2, y2] = ring[(i + 1) % ring.length]
    a += x1 * y2 - x2 * y1
  }
  return a / 2
}

/** n points evenly spaced along a closed polyline. */
export function resample(ring: Pt[], n: number): Pt[] {
  const segs = ring.map((p, i) => {
    const q = ring[(i + 1) % ring.length]
    return { p, q, len: Math.hypot(q[0] - p[0], q[1] - p[1]) }
  })
  const total = segs.reduce((s, g) => s + g.len, 0)
  const out: Pt[] = []
  let k = 0
  let acc = 0
  for (let i = 0; i < n; i++) {
    const d = (total * i) / n
    while (k < segs.length - 1 && acc + segs[k].len < d) acc += segs[k++].len
    const { p, q, len } = segs[k]
    const t = len ? (d - acc) / len : 0
    out.push([p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t])
  }
  return out
}

/** A capsule (a round-capped bar) from a to b, radius r, clockwise. */
function capsule(a: Pt, b: Pt, r: number): Pt[] {
  const ang = Math.atan2(b[1] - a[1], b[0] - a[0])
  const pts: Pt[] = []
  const cap = (c: Pt, from: number) => {
    for (let s = 0; s <= 24; s++) {
      const t = from + (Math.PI * s) / 24
      pts.push([c[0] + r * Math.cos(t), c[1] + r * Math.sin(t)])
    }
  }
  cap(b, ang - Math.PI / 2)
  cap(a, ang + Math.PI / 2)
  return pts
}

/** Rotate the target ring so its points sit closest to the source's, after matching winding. */
function align(from: Pt[], to: Pt[]): Pt[] {
  const n = from.length
  let best = 0
  let bestD = Infinity
  for (let o = 0; o < n; o++) {
    let d = 0
    for (let i = 0; i < n && d < bestD; i++) {
      const q = to[(i + o) % n]
      d += (from[i][0] - q[0]) ** 2 + (from[i][1] - q[1]) ** 2
    }
    if (d < bestD) {
      bestD = d
      best = o
    }
  }
  return from.map((_, i) => to[(i + best) % n])
}

const oriented = (ring: Pt[], clockwise: boolean) => ((area(ring) > 0) === clockwise ? ring : [...ring].reverse())

// The X at 1.2× about the centre: its two bars run between these points, 0.9 thick either side.
const K = 1.2
const s = (n: number) => 10 + (n - 10) * K
const R = 0.75 * K
const TL: Pt = [s(5.75), s(5.75)]
const BR: Pt = [s(14.25), s(14.25)]
const TR: Pt = [s(14.25), s(5.75)]
const BL: Pt = [s(5.75), s(14.25)]

const pathsOf = (svg: string) => [...svg.matchAll(/ d="([^"]+)"/g)].map((m) => m[1])

/** The exact ends, as CSS clip-path values. */
export const TOOLS_CLIP = `path(evenodd, "${pathsOf(TOOLBOX_ICONS.tools).join(' ')}")`
export const X_CLIP = `path("${serialize(parsePath(pathsOf(TOOLBOX_ICONS.x)[0]), K, 10, 10)}")`

type Pair = { from: Pt[]; to: Pt[] }
let pairs: Pair[] | null = null

/** Source ring → target ring, resampled and aligned; built once, on first use. */
export function morphPairs(): Pair[] {
  if (pairs) return pairs
  const [wrenchD, driverD] = pathsOf(TOOLBOX_ICONS.tools)
  const [body, hole] = flatten(parsePath(wrenchD))
  const [handle, tip] = flatten(parsePath(driverD))
  // The hole closes to a point inside the wrench's end of the "/" bar.
  const holeEnd: Pt = [BL[0] + 0.3, BL[1] - 0.3]
  const spec: [Pt[], Pt[], number, boolean][] = [
    [body, capsule(TR, BL, R), 180, true],
    [hole, capsule(holeEnd, holeEnd, 0.001), 32, false],
    // The screwdriver's halves meet under the "/" bar, so the "\" bar shows no seam.
    [handle, capsule([9.6, 9.6], BR, R), 120, true],
    [tip, capsule(TL, [10.4, 10.4], R), 120, true],
  ]
  pairs = spec.map(([a, b, n, cw]) => {
    const from = oriented(resample(a, n), cw)
    return { from, to: align(from, oriented(resample(b, n), cw)) }
  })
  return pairs
}

const r2 = (n: number) => Math.round(n * 100) / 100

/** The polygons at progress t (0 = tools, 1 = X), as path data. */
export function morphPathAt(t: number): string {
  return morphPairs()
    .map(({ from, to }) => {
      const pts = from.map(([x, y], i) => `${r2(x + (to[i][0] - x) * t)} ${r2(y + (to[i][1] - y) * t)}`)
      return `M${pts.join('L')}Z`
    })
    .join('')
}

/** The clip-path at progress t: the exact Heroicons at either end, the interpolated polygons between. */
export function morphClipAt(t: number): string {
  if (t <= 0) return TOOLS_CLIP
  if (t >= 1) return X_CLIP
  return `path("${morphPathAt(t)}")`
}
