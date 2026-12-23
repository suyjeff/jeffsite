import React, { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import type { Clipping } from '../../lib/clippings'
import { cardSize, packClippings, tileSize } from '../../lib/clippings/layout'
import ClippingCard from './ClippingCard'
import ClippingMedia from './ClippingMedia'
import ClippingFocus from './ClippingFocus'

/** Phone-narrow screens (styles/site.css) get a single column of pictures in the page's own scroll. */
const NARROW = '(max-width: 639.98px)'

/** The pages are also rendered at build time, where React warns about layout effects. */
const useIsomorphicLayoutEffect = typeof window === 'undefined' ? useEffect : useLayoutEffect

/** Pull each tile up to the one above it in its column. */
function closeGaps(tiles: HTMLElement[]) {
  for (const el of tiles) el.style.marginTop = ''
  if (window.matchMedia(NARROW).matches) return
  const bottoms: Record<string, number> = {}
  for (const el of tiles) {
    const side = el.dataset.side!
    const gap = el.offsetTop - (bottoms[side] ?? el.offsetTop)
    // Whole pixels: anything less is rounding.
    if (gap > 1) el.style.marginTop = `${-gap}px`
    bottoms[side] = el.offsetTop + el.offsetHeight + parseFloat(getComputedStyle(el).marginBottom)
  }
}

/**
 * A clipping page's pictures, snippets and links: two columns that grow down (lib/clippings/layout) in the page's
 * own scroll. Clicking one opens it (ClippingFocus), except on a card's own link, which goes to its site. On a
 * phone-narrow screen they're a single column (styles/clippings.css).
 */
export default function ClippingCanvas({ clippings }: { clippings: Clipping[] }) {
  const rects = useMemo(() => packClippings(clippings.map((c) => (c.kind === 'picture' ? tileSize(c) : cardSize(c)))), [clippings])
  const firstLeft = rects.findIndex((r) => r.x < 0)
  const tileRefs = useRef<(HTMLElement | null)[]>([])
  const [focused, setFocused] = useState<{ index: number; closing: boolean } | null>(null)

  // Only cards can leave a gap (see styles/clippings.css): pictures are exactly as tall as the packing took them to be.
  useIsomorphicLayoutEffect(() => {
    if (clippings.every((c) => c.kind === 'picture')) return
    const tiles = tileRefs.current.slice(0, clippings.length).filter((el): el is HTMLElement => el !== null)
    const observer = new ResizeObserver(() => closeGaps(tiles))
    tiles.forEach((el) => observer.observe(el))
    closeGaps(tiles)
    return () => observer.disconnect()
  }, [clippings])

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
    const tile = tileRefs.current[restore.current]
    ;(tile?.querySelector<HTMLElement>('.clip-open') ?? tile)?.focus({ preventScroll: true })
    restore.current = null
  }, [focused])

  return (
    <div className="clip-canvas" data-sound="none">
      <div className="clip-plane">
        {clippings.map((c, i) => {
          const r = rects[i]
          const tile = {
            className: 'clip-tile',
            'data-side': r.x < 0 ? 'left' : 'right',
            'data-stagger': i === firstLeft ? '' : undefined,
            'data-lifted': focused?.index === i ? '' : undefined,
          }
          const opener = {
            type: 'button' as const,
            'aria-label': c.alt,
            'data-sound': 'attention',
            // Clicking the same clipping while it's closing sends it back up; any other opens fresh.
            onClick: () => setFocused({ index: i, closing: false }),
          }
          if (c.kind !== 'picture') {
            return (
              // The button lies over the card and under its link: a link can't be inside a button.
              <div
                key={c.id}
                ref={(el) => {
                  tileRefs.current[i] = el
                }}
                {...tile}
                style={{ '--w': `${r.w}px` } as React.CSSProperties}
              >
                <button className="clip-open" {...opener} />
                <ClippingCard clipping={c} />
              </div>
            )
          }
          return (
            <button
              key={c.id}
              ref={(el) => {
                tileRefs.current[i] = el
              }}
              {...tile}
              {...opener}
              style={
                {
                  '--w': `${r.w}px`,
                  '--h': `${r.h}px`,
                  '--aspect': `${c.width} / ${c.height}`,
                  backgroundColor: c.color,
                  backgroundImage: `url(${c.lqip})`,
                } as React.CSSProperties
              }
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
