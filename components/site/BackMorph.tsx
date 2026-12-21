import React, { useEffect, useRef } from 'react'

/**
 * The hash nav's "#" off the home page, which turns into a back arrow while hovered or focused: the four strokes
 * of Heroicons' 24/outline hashtag swing and slide into the three of its arrow-left (the two bars fold into the
 * shaft, the two slants become the head) and back again.
 *
 * Both ends are the exact Heroicons drawings in a 24 box at stroke-width 1.5 with round caps and joins: the
 * outline hashtag, and the arrow-left whose 24/solid drawing is the same three strokes filled in, so it matches
 * the solid arrow it replaces. Each stroke is a <line> whose centre, angle and length are interpolated (placed by a
 * CSS transform, cut to length by its dash), so it works everywhere (Safari can't transition the `d` property). A critically damped spring drives one number
 * (0 = hash, 1 = arrow) and writes the four lines' attributes directly: no React render per frame, no overshoot,
 * and a reversal mid-flight just turns the spring around from where it is, keeping its speed.
 *
 * Under reduced motion this component isn't shown; the nav cross-fades two static icons instead (hashnav.css).
 */

type Seg = { cx: number; cy: number; angle: number; length: number }
type Pt = readonly [number, number]

const seg = ([x1, y1]: Pt, [x2, y2]: Pt): Seg => ({
  cx: (x1 + x2) / 2,
  cy: (y1 + y2) / 2,
  angle: Math.atan2(y2 - y1, x2 - x1),
  length: Math.hypot(x2 - x1, y2 - y1),
})

// HashtagIcon (24/outline): "M5.25 8.25h15m-16.5 7.5h15m-1.8-13.5-3.9 19.5m-2.1-19.5-3.9 19.5"
// ArrowLeftIcon (24/outline): "M10.5 19.5 3 12m0 0 7.5-7.5M3 12h18"
// Paired so each stroke travels the least: bars → shaft, right slant → lower head, left slant → upper head.
// Endpoints are ordered so no stroke flips end for end on the way.
export const MORPH: readonly (readonly [Seg, Seg])[] = [
  [seg([5.25, 8.25], [20.25, 8.25]), seg([3, 12], [21, 12])],
  [seg([3.75, 15.75], [18.75, 15.75]), seg([3, 12], [21, 12])],
  [seg([16.95, 2.25], [13.05, 21.75]), seg([3, 12], [10.5, 19.5])],
  [seg([10.95, 2.25], [7.05, 21.75]), seg([10.5, 4.5], [3, 12])],
]

/** Each stroke at progress t (0 = hash, 1 = arrow): its start point, angle (radians) and length. */
export function strokesAt(t: number): { x: number; y: number; angle: number; length: number }[] {
  return MORPH.map(([a, b]) => {
    const angle = a.angle + (b.angle - a.angle) * t
    const length = a.length + (b.length - a.length) * t
    const cx = a.cx + (b.cx - a.cx) * t
    const cy = a.cy + (b.cy - a.cy) * t
    return { x: cx - (Math.cos(angle) * length) / 2, y: cy - (Math.sin(angle) * length) / 2, angle, length }
  })
}

/** The four strokes' endpoints at progress t. */
export function morphAt(t: number): [number, number, number, number][] {
  return strokesAt(t).map(({ x, y, angle, length }) => [x, y, x + Math.cos(angle) * length, y + Math.sin(angle) * length])
}

/** Every stroke is drawn as a line this long from the origin, placed by a transform and cut to length by a dash. */
const RULE = 24

/** Spring stiffness: critically damped at this angular frequency, 90% of the way in ~130ms, 95% by ~160ms, and it lands (within a tenth of a pixel) by ~210ms. */
const OMEGA = 30
const round = (n: number) => Math.round(n * 1000) / 1000

export default function BackMorph({ className }: { className?: string }) {
  const svgRef = useRef<SVGSVGElement>(null)

  useEffect(() => {
    const svg = svgRef.current
    const item = svg?.closest<HTMLElement>('.hashnav-item')
    if (!svg || !item) return
    const lines = [...svg.querySelectorAll('line')]
    const hoverNone = typeof window.matchMedia === 'function' ? window.matchMedia('(hover: none), (pointer: coarse)') : null

    let x = 0
    let v = 0
    let target = 0
    let frame = 0
    let last = 0

    // Transform and dash only: neither touches layout, so a frame is a style change and a 16px repaint.
    const draw = () => {
      strokesAt(x).forEach(({ x: sx, y: sy, angle, length }, i) => {
        const l = lines[i].style
        l.transform = `translate(${round(sx)}px, ${round(sy)}px) rotate(${round((angle * 180) / Math.PI)}deg)`
        l.strokeDasharray = `${round(length)} ${RULE * 2}`
      })
    }

    const step = (now: number) => {
      // Clamp the step so a dropped frame or a background tab can't fling it.
      const dt = Math.min((now - last) / 1000, 1 / 30)
      last = now
      // Critically damped spring towards the target, integrated in two half steps for stability.
      for (let k = 0; k < 2; k++) {
        const h = dt / 2
        const a = -OMEGA * OMEGA * (x - target) - 2 * OMEGA * v
        v += a * h
        x += v * h
      }
      if (Math.abs(x - target) < 0.02 && Math.abs(v) < 0.5) {
        x = target
        v = 0
        frame = 0
        draw()
        return
      }
      draw()
      frame = requestAnimationFrame(step)
    }

    const to = (t: number) => {
      target = t
      if (frame || x === t) return
      last = performance.now()
      frame = requestAnimationFrame(step)
    }

    const jump = (t: number) => {
      cancelAnimationFrame(frame)
      frame = 0
      target = x = t
      v = 0
      draw()
    }

    const hovered = { mouse: false, focus: false }
    const update = () => to(hovered.mouse || hovered.focus ? 1 : 0)
    const onEnter = (e: PointerEvent) => {
      if (e.pointerType !== 'mouse') return
      hovered.mouse = true
      update()
    }
    const onLeave = (e: PointerEvent) => {
      if (e.pointerType !== 'mouse') return
      hovered.mouse = false
      update()
    }
    const onFocus = () => {
      hovered.focus = item.matches(':focus-visible')
      update()
    }
    const onBlur = () => {
      hovered.focus = false
      update()
    }
    // Touch has no hover, so there the arrow is simply drawn.
    const onMedia = () => jump(hoverNone?.matches || item.matches(':hover') ? 1 : 0)

    onMedia()
    item.addEventListener('pointerenter', onEnter)
    item.addEventListener('pointerleave', onLeave)
    item.addEventListener('focus', onFocus)
    item.addEventListener('blur', onBlur)
    hoverNone?.addEventListener('change', onMedia)
    return () => {
      cancelAnimationFrame(frame)
      item.removeEventListener('pointerenter', onEnter)
      item.removeEventListener('pointerleave', onLeave)
      item.removeEventListener('focus', onFocus)
      item.removeEventListener('blur', onBlur)
      hoverNone?.removeEventListener('change', onMedia)
    }
  }, [])

  const start = strokesAt(0)
  return (
    <svg
      ref={svgRef}
      className={className}
      data-variant="morph"
      width={16}
      height={16}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={1.5}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
    >
      {start.map(({ x, y, angle, length }, i) => (
        <line
          key={i}
          x1={0}
          y1={0}
          x2={RULE}
          y2={0}
          style={{
            transform: `translate(${round(x)}px, ${round(y)}px) rotate(${round((angle * 180) / Math.PI)}deg)`,
            strokeDasharray: `${round(length)} ${RULE * 2}`,
          }}
        />
      ))}
    </svg>
  )
}
