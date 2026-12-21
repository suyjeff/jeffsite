import { describe, expect, it } from 'vitest'
import {
  ARC_END,
  ARC_RADIUS,
  ARC_START,
  BAND,
  BUTTON,
  CX,
  CY,
  FAN_RADIUS,
  STOPS,
  bandPath,
  fanPositions,
  polar,
  stopAngle,
  stopAt,
  stopForKey,
} from '../geometry'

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
    expect(at(ARC_START + 5)).toBe(0)
    expect(at(181)).toBe(0)
    expect(at(179)).toBe(0)
    expect(at(stopAngle(1) + 5)).toBe(1)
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

describe('meter bounds', () => {
  /** Every point of the band's outline (its two edges and round caps), relative to the button's centre. */
  const outline = () => {
    const pts: { x: number; y: number }[] = []
    const ro = ARC_RADIUS + BAND / 2
    const ri = ARC_RADIUS - BAND / 2
    for (let a = ARC_END; a <= ARC_START; a += 0.5) pts.push(polar(a, ro), polar(a, ri))
    for (const end of [ARC_START, ARC_END]) {
      const c = polar(end, ARC_RADIUS)
      for (let t = 0; t < 360; t += 2) pts.push(polar(t, BAND / 2, c.x, c.y))
    }
    return pts
  }
  it('never dips below the button', () => {
    const bottom = Math.max(...outline().map((p) => p.y))
    expect(bottom).toBeLessThanOrEqual(BUTTON / 2 + 0.01)
  })
  it('starts in line with the button: its first end sits on the button\'s bottom edge', () => {
    const c = polar(ARC_START, ARC_RADIUS)
    expect(c.y + BAND / 2).toBeCloseTo(BUTTON / 2, 1)
  })
  it('never reaches past the button\'s right side, and ends flush with it', () => {
    const right = Math.max(...outline().map((p) => p.x))
    expect(right).toBeLessThanOrEqual(BUTTON / 2 + 0.01)
    expect(polar(ARC_END, ARC_RADIUS).x + BAND / 2).toBeCloseTo(BUTTON / 2, 1)
  })
  it('keeps the button clear', () => {
    expect(ARC_RADIUS - BAND / 2).toBeGreaterThan(BUTTON / 2 + 8)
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
