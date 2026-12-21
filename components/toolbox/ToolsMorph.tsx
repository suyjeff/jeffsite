import React, { useEffect, useRef } from 'react'
import { TOOLS_CLIP, morphClipAt } from './morphGeometry'

/**
 * The toolbox button's glyph: Heroicons' wrench-screwdriver, which morphs into the X while a panel is open and
 * back again (geometry in ./toolsMorph). Like the hash nav's BackMorph, a critically damped spring drives one
 * number (0 = tools, 1 = X) and writes the clip-path directly: no React render per frame, no overshoot, and a
 * reversal mid-flight turns the spring around from where it is, keeping its speed.
 *
 * The glyph is painted like every toolbox icon (.tb-icon-paint takes the skin's fill; the outer span is free for
 * the skin's drop shadows), only clipped to the morphing shape instead of masked. Under reduced motion this isn't
 * shown; the button cross-fades the two static icons instead (styles/toolbox.css).
 */

/** Critically damped at this angular frequency: 90% of the way in ~110ms, settled by ~200ms. */
const OMEGA = 34

export default function ToolsMorph({ x }: { x: boolean }) {
  const paintRef = useRef<HTMLSpanElement>(null)
  const ctl = useRef<{ to: (t: number) => void } | null>(null)

  useEffect(() => {
    const paint = paintRef.current
    if (!paint) return
    const reduce = typeof window.matchMedia === 'function' ? window.matchMedia('(prefers-reduced-motion: reduce)') : null

    let p = x ? 1 : 0
    let v = 0
    let target = p
    let frame = 0
    let last = 0
    const draw = () => {
      paint.style.clipPath = morphClipAt(p)
    }

    const step = (now: number) => {
      const dt = Math.min((now - last) / 1000, 1 / 30)
      last = now
      for (let k = 0; k < 2; k++) {
        const h = dt / 2
        const a = -OMEGA * OMEGA * (p - target) - 2 * OMEGA * v
        v += a * h
        p += v * h
      }
      if (Math.abs(p - target) < 0.004 && Math.abs(v) < 0.3) {
        p = target
        v = 0
        frame = 0
        draw()
        return
      }
      draw()
      frame = requestAnimationFrame(step)
    }

    ctl.current = {
      to: (t: number) => {
        target = t
        if (reduce?.matches) {
          cancelAnimationFrame(frame)
          frame = 0
          p = t
          v = 0
          draw()
          return
        }
        if (frame || p === t) return
        last = performance.now()
        frame = requestAnimationFrame(step)
      },
    }
    draw()
    return () => {
      cancelAnimationFrame(frame)
      ctl.current = null
    }
    // Mount only: later changes of `x` go through ctl.to below.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  useEffect(() => {
    ctl.current?.to(x ? 1 : 0)
  }, [x])

  return (
    <span className="tb-icon tb-button-icon" aria-hidden="true">
      <span ref={paintRef} className="tb-icon-paint tb-icon-paint-morph" style={{ clipPath: TOOLS_CLIP }} />
    </span>
  )
}
