import React, { useEffect, useRef, useState } from 'react'
import type { ClippingSet } from '../../lib/site'
import { clippingSets, stillFor, type Clipping } from '../../lib/clippings'
import { BASE_WIDTH, cardSize, fanSize, tileSize } from '../../lib/clippings/layout'
import { GutterPortal } from '../site/SiteShell'
import ClippingCard from './ClippingCard'

/** How many pictures fan out. */
const COUNT = 5
/**
 * Where each picture lands, from the middle of the right gutter, and its tilt: the collage in the Figma frame
 * ("thoughts - hover - clippings"), measured at 1440 wide. Later ones sit on top.
 */
const SLOTS = [
  { x: -82, y: -107, r: -4 },
  { x: 70, y: -155, r: 5 },
  { x: 66, y: -12, r: 4 },
  { x: -85, y: 49, r: -3 },
  { x: 27, y: 134, r: 3 },
]
/** A set with a single clipping shows it in the middle. */
const ALONE = { x: 0, y: 0, r: -3 }
/** The collage's width (slot spread plus a picture); a narrower gutter shrinks it, under MIN_FIT it hides. */
const SPAN = 360
const MIN_FIT = 0.6

const sizeOf = (c: Clipping) => fanSize(c.kind === 'picture' ? tileSize(c) : cardSize(c))

function pick(items: Clipping[]): Clipping[] {
  const pool = [...items]
  for (let i = pool.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[pool[i], pool[j]] = [pool[j], pool[i]]
  }
  return pool.slice(0, COUNT)
}

/**
 * The clippings that fan out into the right gutter while a clippings row on /thoughts is hovered or focused:
 * five at random, growing from nothing at the gutter's midpoint to half their canvas size, tilted like a
 * collage, and shrinking back into that point as they fade when the row is left. ClippingRow keeps this mounted
 * and flips `open`; CSS transitions do the motion, so a quick in-and-out just turns around. Nothing loads until
 * the first hover, an empty set shows nothing, and it's hidden on touch screens and in a too-narrow gutter.
 */
export default function ClippingFan({ set, open }: { set: ClippingSet; open: boolean }) {
  const items = clippingSets[set]
  const [shown, setShown] = useState<Clipping[] | null>(null)
  const [fit, setFit] = useState(1)
  const [out, setOut] = useState(false)
  const lastClose = useRef(0)

  // A fresh draw each time it opens from fully closed; the first open also mounts (and loads) the pictures.
  useEffect(() => {
    if (!open || !items.length) {
      if (!open) lastClose.current = performance.now()
      setOut(false)
      return
    }
    const settled = performance.now() - lastClose.current > 250
    if (!shown || settled) {
      const draw = pick(items)
      // Preload at the size shown, so they arrive together.
      const dpr = window.devicePixelRatio || 1
      draw.forEach((c) => {
        if (c.kind !== 'picture') return
        const img = new Image()
        img.src = stillFor(c, sizeOf(c).w, dpr).src
      })
      setShown(draw)
    }
    const host = document.getElementById('gutter-right')
    setFit(host ? Math.min(1, host.clientWidth / SPAN) : 1)
    // Mount closed first, then open on the next frame, so the transition runs from the origin.
    // `raf` follows the pending frame, so leaving between the two cancels the second and the fan can't open late.
    let raf = requestAnimationFrame(() => {
      raf = requestAnimationFrame(() => setOut(true))
    })
    return () => cancelAnimationFrame(raf)
  }, [open, items])

  if (!shown || fit < MIN_FIT) return null

  return (
    <GutterPortal>
      <div className="clip-fan" data-open={out ? '' : undefined} style={{ ['--fit' as string]: fit }} aria-hidden>
        {shown.map((c, i) => {
          const { w: width, h: height } = sizeOf(c)
          const slot = shown.length === 1 ? ALONE : SLOTS[i]
          const place = {
            width,
            marginLeft: -width / 2,
            marginTop: -height / 2,
            '--x': `${slot.x}px`,
            '--y': `${slot.y}px`,
            '--r': `${slot.r}deg`,
            '--i': i,
          } as React.CSSProperties
          if (c.kind !== 'picture') {
            return (
              <div
                key={`${c.id}-${i}`}
                className="clip-fan-pic"
                style={{ ...place, ['--k' as string]: width / BASE_WIDTH }}
              >
                <ClippingCard clipping={c} inert />
              </div>
            )
          }
          const dpr = typeof window === 'undefined' ? 1 : window.devicePixelRatio || 1
          return (
            <img
              key={`${c.id}-${i}`}
              className="clip-fan-pic"
              src={stillFor(c, width, dpr).src}
              alt=""
              width={width}
              height={height}
              decoding="async"
              draggable={false}
              style={{ ...place, height, backgroundColor: c.color }}
            />
          )
        })}
      </div>
    </GutterPortal>
  )
}
