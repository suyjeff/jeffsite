import { describe, expect, it } from 'vitest'
import { ARC_RADIUS, BAND, CX, CY } from '../geometry'
import { LENSES, MAX_PULL, lensMap, lensScale, pull } from '../lens'

/** Where the backdrop shown at (x, y) comes from, relative to it, in px: what feDisplacementMap does with the map. */
function shift(id: string, x: number, y: number) {
  const lens = LENSES.find((l) => l.id === id)!
  const map = lensMap(lens, 1)
  const at = (Math.floor(y) * map.width + Math.floor(x)) * 4
  const px = (v: number) => (v / 255 - 0.5) * lensScale(lens)
  return { x: px(map.data[at]), y: px(map.data[at + 1]) }
}

describe('liquid glass refraction', () => {
  it('pulls hardest at the edge and only eases off, to nothing past the outer quarter', () => {
    expect(pull(0)).toBe(MAX_PULL)
    for (let d = 0; d < 0.5; d += 0.01) expect(pull(d + 0.01)).toBeLessThanOrEqual(pull(d))
    expect(pull(0.25)).toBe(0)
    expect(pull(0.5)).toBe(0)
  })

  it('bends every edge of the button towards its middle and leaves the middle alone', () => {
    expect(shift('lg-lens-button', 0, 22).x).toBeGreaterThan(10)
    expect(shift('lg-lens-button', 43, 22).x).toBeLessThan(-10)
    expect(shift('lg-lens-button', 22, 0).y).toBeGreaterThan(10)
    expect(shift('lg-lens-button', 22, 43).y).toBeLessThan(-10)
    expect(Math.abs(shift('lg-lens-button', 22, 22).x)).toBeLessThan(0.2)
  })

  it('bends the pill sideways along its straight sides', () => {
    const side = shift('lg-lens-pill', 0, 77)
    expect(side.x).toBeGreaterThan(8)
    expect(Math.abs(side.y)).toBeLessThan(0.2)
  })

  it('bends the meter towards the middle of its band from both edges', () => {
    const top = CY - ARC_RADIUS
    expect(shift('lg-lens-meter', CX, top - BAND / 2 + 0.5).y).toBeGreaterThan(5)
    expect(shift('lg-lens-meter', CX, top + BAND / 2 - 0.5).y).toBeLessThan(-5)
    expect(Math.abs(shift('lg-lens-meter', CX, top).y)).toBeLessThan(0.2)
  })
})
