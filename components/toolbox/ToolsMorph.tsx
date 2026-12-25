import { useEffect, useRef } from 'react'
import { createSpring } from '../../lib/spring'
import { TOOLS_CLIP, morphClipAt } from './morphGeometry'

/**
 * The toolbox button's glyph: Heroicons' wrench-screwdriver, which morphs into the X while a panel is open and
 * back again (geometry in ./morphGeometry). A spring (lib/spring.ts) drives one number (0 = tools, 1 = X) and writes the
 * clip-path directly: no React render per frame.
 *
 * The glyph is painted like every toolbox icon (.tb-icon-paint takes the skin's fill; the outer span is free for
 * the skin's drop shadows), only clipped to the morphing shape instead of masked. Under reduced motion this isn't
 * shown; the button cross-fades the two static icons instead (styles/toolbox.css).
 */

/** Critically damped at this angular frequency: 90% of the way in ~110ms, settled by ~200ms. */
const OMEGA = 34

export default function ToolsMorph({ x }: { x: boolean }) {
  const paintRef = useRef<HTMLSpanElement>(null)
  const spring = useRef<ReturnType<typeof createSpring> | null>(null)

  useEffect(() => {
    spring.current = createSpring(OMEGA, { distance: 0.004, speed: 0.3 }, (t) => {
      paintRef.current!.style.clipPath = morphClipAt(t)
    })
    return spring.current.stop
  }, [])

  useEffect(() => spring.current?.to(x ? 1 : 0), [x])

  return (
    <span className="tb-icon tb-button-icon" aria-hidden="true">
      <span ref={paintRef} className="tb-icon-paint tb-icon-paint-morph" style={{ clipPath: TOOLS_CLIP }} />
    </span>
  )
}
