import { describe, expect, it } from 'vitest'
import { strokesAt } from '../BackMorph'

/** The four strokes' endpoints at progress t. */
const morphAt = (t: number) =>
  strokesAt(t).map(({ x, y, angle, length }) => [x, y, x + Math.cos(angle) * length, y + Math.sin(angle) * length])

// Heroicons 24/outline, as absolute segments.
const HASH = [
  [5.25, 8.25, 20.25, 8.25],
  [3.75, 15.75, 18.75, 15.75],
  [16.95, 2.25, 13.05, 21.75],
  [10.95, 2.25, 7.05, 21.75],
]
const ARROW = [
  [3, 12, 21, 12],
  [3, 12, 21, 12],
  [3, 12, 10.5, 19.5],
  [10.5, 4.5, 3, 12],
]

const close = (got: number[][], want: number[][]) =>
  got.forEach((line, i) => line.forEach((n, j) => expect(n).toBeCloseTo(want[i][j], 6)))

describe('BackMorph geometry', () => {
  it('starts as the exact Heroicons hashtag', () => close(morphAt(0), HASH))
  it('ends as the exact Heroicons arrow-left', () => close(morphAt(1), ARROW))
  it('keeps every stroke inside the 24 box on the way', () => {
    for (let t = 0; t <= 1; t += 0.05) for (const n of morphAt(t).flat()) expect(n).toBeGreaterThanOrEqual(0), expect(n).toBeLessThanOrEqual(24)
  })
})
