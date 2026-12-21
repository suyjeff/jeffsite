import { describe, expect, it } from 'vitest'
import { ARC_END, ARC_START, CX, CY, FAN_RADIUS, STOPS, bandPath, fanPositions, polar, stopAngle, stopAt, stopForKey } from '../geometry'

describe('stops', () => {
  it('spread evenly from start to end', () => {
    expect(stopAngle(0)).toBe(ARC_START)
    expect(stopAngle(STOPS - 1)).toBe(ARC_END)
  })
})

describe('stopAt', () => {
  const at = (angle: number, r = 80) => {
    const p = polar(angle, r, CX, CY)
    return stopAt(p.x, p.y)
  }
  it('finds each stop from a point on it', () => {
    for (let i = 0; i < STOPS; i++) expect(at(stopAngle(i))).toBe(i)
  })
  it('snaps to the nearest stop', () => {
    expect(at(stopAngle(1) + 15)).toBe(1)
    expect(at(stopAngle(1) - 15)).toBe(1)
    expect(at(stopAngle(1) - 25)).toBe(2)
  })
  it('works across the 180° seam', () => {
    expect(at(185)).toBe(0)
    expect(at(175)).toBe(1)
  })
  it('clamps past either end', () => {
    expect(at(260)).toBe(0)
    expect(at(-30)).toBe(STOPS - 1)
    expect(at(20)).toBe(STOPS - 1)
  })
  it('ignores distance from the centre', () => {
    expect(at(stopAngle(2), 20)).toBe(2)
    expect(at(stopAngle(2), 200)).toBe(2)
  })
})

describe('stopForKey', () => {
  it('steps and clamps', () => {
    expect(stopForKey('ArrowUp', 0)).toBe(1)
    expect(stopForKey('ArrowRight', 3)).toBe(3)
    expect(stopForKey('ArrowDown', 0)).toBe(0)
    expect(stopForKey('ArrowLeft', 2)).toBe(1)
    expect(stopForKey('Home', 2)).toBe(0)
    expect(stopForKey('End', 0)).toBe(3)
    expect(stopForKey('a', 0)).toBeNull()
  })
})

describe('paths', () => {
  it('draws a closed band with round ends', () => {
    const d = bandPath(ARC_START, ARC_END)
    expect(d.startsWith('M ')).toBe(true)
    expect(d.endsWith('Z')).toBe(true)
    expect(d.match(/A /g)).toHaveLength(4)
  })
  it('places the fan on its arc, never below the button, orbs not touching', () => {
    const ORB = 34
    const BUTTON = 44
    const pts = fanPositions()
    expect(pts).toHaveLength(STOPS)
    for (const p of pts) {
      expect(Math.hypot(p.x, p.y)).toBeCloseTo(FAN_RADIUS, 0)
      // No orb's bottom edge lower than the button's bottom edge.
      expect(p.y + ORB / 2).toBeLessThanOrEqual(BUTTON / 2)
      // None overlaps the button.
      expect(Math.hypot(p.x, p.y)).toBeGreaterThan((ORB + BUTTON) / 2 + 8)
    }
    for (let i = 1; i < pts.length; i++)
      expect(Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)).toBeGreaterThan(ORB + 6)
    // Left of the button first, straight above it last.
    expect(pts[0].x).toBeLessThan(0)
    expect(pts[0].y).toBeCloseTo(0, 5)
    expect(pts[STOPS - 1].x).toBeCloseTo(0, 5)
    expect(pts[STOPS - 1].y).toBeLessThan(0)
  })
})
