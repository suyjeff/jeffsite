import { describe, expect, it } from 'vitest'
import {
  FAN_MAX,
  GAP,
  MAX_HEIGHT,
  bounds,
  clampPan,
  fanSize,
  fitsFrame,
  formatAdded,
  packClippings,
  restingX,
  tileSize,
  type Rect,
} from '../layout'

const sizes = [
  { width: 640, height: 492 },
  { width: 1080, height: 1081 },
  { width: 1080, height: 1350 },
  { width: 1080, height: 1070 },
  { width: 273, height: 71 },
  { width: 1850, height: 924 },
  { width: 800, height: 1200 },
  { width: 1200, height: 900 },
  { width: 900, height: 900 },
  { width: 1000, height: 1400 },
  { width: 1600, height: 900 },
  { width: 700, height: 1000 },
].map(tileSize)

const apart = (a: Rect, b: Rect) =>
  a.x + a.w + GAP <= b.x || b.x + b.w + GAP <= a.x || a.y + a.h + GAP <= b.y || b.y + b.h + GAP <= a.y

describe('tileSize', () => {
  it('keeps square pictures at the base width and tall ones narrower than wide ones', () => {
    expect(tileSize({ width: 1080, height: 1080 })).toEqual({ w: 306, h: 306 })
    expect(tileSize({ width: 1080, height: 1350 }).w).toBeLessThan(306)
    expect(tileSize({ width: 640, height: 492 }).w).toBeGreaterThan(306)
  })

  it('never upscales a small picture', () => {
    expect(tileSize({ width: 273, height: 71 })).toEqual({ w: 273, h: 71 })
  })
})

describe('packClippings', () => {
  const rects = packClippings(sizes)

  it('starts just right of the centre line at the top', () => {
    expect(rects[0]).toMatchObject({ x: GAP / 2, y: 0 })
  })

  it('keeps every picture at least 16px from every other', () => {
    for (let i = 0; i < rects.length; i++)
      for (let j = i + 1; j < rects.length; j++) expect(apart(rects[i], rects[j]), `${i} vs ${j}`).toBe(true)
  })

  it('never places a picture above the top of the canvas', () => {
    expect(Math.min(...rects.map((r) => r.y))).toBeGreaterThanOrEqual(0)
  })

  it('keeps every picture its own size', () => {
    rects.forEach((r, i) => expect({ w: r.w, h: r.h }).toEqual(sizes[i]))
  })

  it('is deterministic', () => {
    expect(packClippings(sizes)).toEqual(rects)
  })

  it('never moves existing pictures when one is added', () => {
    for (let n = 1; n < sizes.length; n++) expect(packClippings(sizes.slice(0, n))).toEqual(rects.slice(0, n))
  })

  it('staggers side-by-side neighbours instead of lining their tops up', () => {
    expect(rects[1].y).not.toBe(rects[0].y)
  })

  it('handles an empty set', () => {
    expect(packClippings([])).toEqual([])
  })
})

describe('clampPan', () => {
  const big = bounds([{ x: -300, y: 0, w: 1400, h: 1200 }])
  const view = { width: 1000, height: 600 }

  it('leaves a pan inside the range alone', () => {
    expect(clampPan({ x: -300, y: -100 }, big, view)).toEqual({ x: -300, y: -100 })
  })

  it('stops the top of a tall cluster from coming down past where the canvas starts', () => {
    expect(clampPan({ x: 0, y: 200 }, big, view).y).toBe(0)
  })

  it('stops a big cluster once its far edges are just inside the view', () => {
    // maxY 1200 can rise until it sits 40px above the bottom (600 - 40); maxX 1100 until 40px inside the right edge.
    expect(clampPan({ x: -5000, y: -5000 }, big, view)).toEqual({ x: 500 - 40 - 1100, y: 600 - 40 - 1200 })
    // minX -300 can come right until it sits 40px inside the left edge.
    expect(clampPan({ x: 5000, y: 0 }, big, view).x).toBe(-500 + 40 + 300)
  })

  it('lets a small cluster move around inside the view but not leave it', () => {
    const small = bounds([{ x: 8, y: 0, w: 300, h: 300 }])
    expect(clampPan({ x: -200, y: 100 }, small, view)).toEqual({ x: -200, y: 100 })
    expect(clampPan({ x: 5000, y: 5000 }, small, view)).toEqual({ x: 500 - 40 - 308, y: 600 - 40 - 300 })
    expect(clampPan({ x: -5000, y: -5000 }, small, view)).toEqual({ x: -500 + 40 - 8, y: 0 })
  })
})

describe('fitsFrame', () => {
  const five = bounds(packClippings(sizes.slice(0, 5)))

  it('fits five pictures on a laptop screen', () => {
    expect(fitsFrame(five, { width: 1200, height: 800 })).toBe(true)
  })

  it('stops fitting once the set is wider than the canvas or taller than the screen', () => {
    const w = five.maxX - five.minX
    const h = five.maxY - five.minY
    expect(fitsFrame(five, { width: w, height: h })).toBe(true)
    expect(fitsFrame(five, { width: w - 1, height: h })).toBe(false)
    expect(fitsFrame(five, { width: w, height: h - 1 })).toBe(false)
  })

  it('outgrows the frame as the set grows', () => {
    expect(fitsFrame(bounds(packClippings(sizes)), { width: 1200, height: 800 })).toBe(false)
  })

  it('fits an empty set', () => {
    expect(fitsFrame(bounds([]), { width: 0, height: 0 })).toBe(true)
  })
})

describe('restingX', () => {
  it('leaves a cluster where it was laid out when it already clears the edges', () => {
    expect(restingX(bounds([{ x: 8, y: 0, w: 300, h: 300 }]), 1000)).toBe(0)
  })

  it('nudges a cluster that hangs off one edge back in, 40px from it', () => {
    const box = bounds([{ x: -300, y: 0, w: 900, h: 300 }])
    expect(restingX(box, 1000)).toBe(500 - 40 - 600)
    expect(restingX(bounds([{ x: -900, y: 0, w: 600, h: 300 }]), 1000)).toBe(-500 + 40 + 900)
  })

  it('splits the room evenly when there is less than 40px either side', () => {
    const box = bounds([{ x: 0, y: 0, w: 960, h: 300 }])
    expect(restingX(box, 980)).toBe(490 - 10 - 960)
  })
})

describe('formatAdded', () => {
  it('writes the date out the way the focus view shows it', () => {
    expect(formatAdded('2026-12-20')).toBe('Sunday, December 20th, 2026')
    expect(formatAdded('2026-12-01')).toBe('Tuesday, December 1st, 2026')
    expect(formatAdded('2026-12-22')).toBe('Tuesday, December 22nd, 2026')
    expect(formatAdded('2026-12-13')).toBe('Sunday, December 13th, 2026')
  })
})

describe('extreme aspect ratios', () => {
  it('a very tall picture narrows instead of growing past MAX_HEIGHT', () => {
    const t = tileSize({ width: 1000, height: 6000 })
    expect(t.h).toBeLessThanOrEqual(MAX_HEIGHT)
    expect(t.w / t.h).toBeCloseTo(1000 / 6000, 1)
  })
  it('a thin banner keeps its shape and a non-zero height', () => {
    const t = tileSize({ width: 273, height: 71 })
    expect(t).toEqual({ w: 273, h: 71 })
    expect(tileSize({ width: 5000, height: 1 }).h).toBeGreaterThanOrEqual(1)
  })
  it('the fan fits every picture inside its box', () => {
    for (const s of [{ width: 1000, height: 6000 }, { width: 6000, height: 200 }, { width: 1080, height: 1350 }]) {
      const f = fanSize(s)
      expect(f.w).toBeLessThanOrEqual(FAN_MAX.w)
      expect(f.h).toBeLessThanOrEqual(FAN_MAX.h)
    }
  })
  it('leaves ordinary pictures at half their tile', () => {
    const t = tileSize({ width: 1080, height: 1080 })
    expect(fanSize({ width: 1080, height: 1080 })).toEqual({ w: Math.round(t.w / 2), h: Math.round(t.h / 2) })
  })
})
