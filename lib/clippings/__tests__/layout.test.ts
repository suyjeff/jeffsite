import { describe, expect, it } from 'vitest'
import {
  FAN_MAX,
  MAX_HEIGHT,
  fanSize,
  formatAdded,
  columnsFor,
  tileSize,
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

describe('columnsFor', () => {
  it('starts on the right, then puts each picture at the bottom of the shorter column', () => {
    const tall = (...hs: number[]) => columnsFor(hs.map((h) => ({ h })))
    expect(tall(100, 100, 100, 100)).toEqual(['right', 'left', 'right', 'left'])
    expect(tall(400, 100, 100, 100, 100, 100)).toEqual(['right', 'left', 'left', 'left', 'left', 'right'])
  })

  it('never moves existing pictures when one is added', () => {
    for (let n = 1; n < sizes.length; n++) expect(columnsFor(sizes.slice(0, n))).toEqual(columnsFor(sizes).slice(0, n))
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
  it('a thin banner keeps a non-zero height', () => {
    expect(tileSize({ width: 5000, height: 1 }).h).toBeGreaterThanOrEqual(1)
  })
  it('the fan fits every picture inside its box', () => {
    for (const s of [{ width: 1000, height: 6000 }, { width: 6000, height: 200 }, { width: 1080, height: 1350 }]) {
      const f = fanSize(tileSize(s))
      expect(f.w).toBeLessThanOrEqual(FAN_MAX.w)
      expect(f.h).toBeLessThanOrEqual(FAN_MAX.h)
    }
  })
  it('leaves ordinary pictures at half their tile', () => {
    const t = tileSize({ width: 1080, height: 1080 })
    expect(fanSize(t)).toEqual({ w: Math.round(t.w / 2), h: Math.round(t.h / 2) })
  })
})
