import { describe, expect, it } from 'vitest'
import { TOOLBOX_ICONS } from '../icons'
import { X_CLIP, TOOLS_CLIP, area, flatten, morphClipAt, morphPairs, parsePath } from '../morphGeometry'

const pathsOf = (svg: string) => [...svg.matchAll(/ d="([^"]+)"/g)].map((m) => m[1])

describe('toolbox button morph', () => {
  it('starts as the exact Heroicons wrench-screwdriver', () => {
    expect(morphClipAt(0)).toBe(TOOLS_CLIP)
    for (const d of pathsOf(TOOLBOX_ICONS.tools)) expect(TOOLS_CLIP).toContain(d)
  })

  it('ends as the exact Heroicons x-mark, at 1.2x about the centre', () => {
    expect(morphClipAt(1)).toBe(X_CLIP)
    const want = flatten(parsePath(pathsOf(TOOLBOX_ICONS.x)[0]))[0].map(([x, y]) => [10 + (x - 10) * 1.2, 10 + (y - 10) * 1.2])
    const got = flatten(parsePath(X_CLIP.slice(6, -2)))[0]
    expect(got.length).toBe(want.length)
    got.forEach(([x, y], i) => {
      expect(x).toBeCloseTo(want[i][0], 2)
      expect(y).toBeCloseTo(want[i][1], 2)
    })
  })

  it('pairs each outline with a target of the same length and winding', () => {
    for (const { from, to } of morphPairs()) {
      expect(to.length).toBe(from.length)
      if (Math.abs(area(to)) > 0.01) expect(Math.sign(area(to))).toBe(Math.sign(area(from)))
    }
  })

  it('stays inside the 20px box on the way', () => {
    for (let t = 0.05; t < 1; t += 0.05) {
      const nums = morphClipAt(t).match(/-?\d+(\.\d+)?/g)!.map(Number)
      for (const n of nums) expect(n >= 0 && n <= 20).toBe(true)
    }
  })
})
