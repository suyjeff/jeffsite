import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import type { Clipping } from '../../lib/clippings'
import { packClippings, packedHeight, tileSize } from '../../lib/clippings/layout'
import ClippingMedia from './ClippingMedia'
import ClippingFocus from './ClippingFocus'

/** Phone-narrow screens (styles/site.css) get a single column of pictures in the page's own scroll. */
const NARROW = '(max-width: 639.98px)'

/**
 * A clipping page's pictures: two columns that grow down (lib/clippings/layout) in the page's own scroll. Clicking
 * a picture opens it (ClippingFocus). On a phone-narrow screen they're a single column (styles/clippings.css).
 */
export default function ClippingCanvas({ clippings }: { clippings: Clipping[] }) {
  const rects = useMemo(() => packClippings(clippings.map((c) => tileSize(c))), [clippings])
  const tileRefs = useRef<(HTMLButtonElement | null)[]>([])
  const [focused, setFocused] = useState<{ index: number; closing: boolean } | null>(null)

  const close = useCallback(() => setFocused((f) => (f ? { ...f, closing: true } : f)), [])
  // Back to the picture it came from once it's visible again, without the browser scrolling anything.
  const restore = useRef<number | null>(null)
  const closed = useCallback(() => {
    setFocused((f) => {
      // Only a close that is still wanted finishes; a picture re-opened or replaced meanwhile stays up.
      if (!f?.closing) return f
      restore.current = f.index
      return null
    })
  }, [])
  useEffect(() => {
    if (focused || restore.current === null) return
    tileRefs.current[restore.current]?.focus({ preventScroll: true })
    restore.current = null
  }, [focused])

  return (
    <div
      className="clip-canvas"
      data-sound="none"
      style={{ ['--clip-height' as string]: `${packedHeight(rects)}px` }}
    >
      <div className="clip-plane">
        {clippings.map((c, i) => {
          const r = rects[i]
          return (
            <button
              key={c.id}
              ref={(el) => {
                tileRefs.current[i] = el
              }}
              type="button"
              className="clip-tile"
              aria-label={c.alt}
              data-sound="attention"
              data-lifted={focused?.index === i ? '' : undefined}
              style={
                {
                  '--x': `${r.x}px`,
                  '--y': `${r.y}px`,
                  '--w': `${r.w}px`,
                  '--h': `${r.h}px`,
                  '--aspect': `${c.width} / ${c.height}`,
                  backgroundColor: c.color,
                  backgroundImage: `url(${c.lqip})`,
                } as React.CSSProperties
              }
              // Clicking the same picture while it's closing sends it back up; any other opens fresh.
              onClick={() => setFocused({ index: i, closing: false })}
            >
              <ClippingMedia clipping={c} width={r.w} sizes={`${NARROW} calc(100vw - 40px), ${r.w}px`} />
            </button>
          )
        })}
      </div>
      {focused ? (
        <ClippingFocus
          key={focused.index}
          clipping={clippings[focused.index]}
          tile={tileRefs.current[focused.index]!}
          closing={focused.closing}
          onClose={close}
          onClosed={closed}
        />
      ) : null}
    </div>
  )
}
