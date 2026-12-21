import React, { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import type { Clipping } from '../../lib/clippings'
import { bounds, clampPan, fitsFrame, packClippings, restingX, tileSize } from '../../lib/clippings/layout'
import ClippingMedia from './ClippingMedia'
import ClippingFocus from './ClippingFocus'

/** How far the pointer moves before a press becomes a pan (and stops being a click on a picture). */
const DRAG_SLOP = 4
/** Room kept between a keyboard-focused picture and the canvas's edge when it's panned into view. */
const FOCUS_PAD = 40
const LINE = 16
/** The plane's top sits this far into the canvas (styles/clippings.css), so pictures begin 40px under the text. */
const PLANE_TOP = 24
/** Room under the last picture when the canvas sits still and the page scrolls. */
const STILL_BOTTOM = 40
/** Phone-narrow screens (styles/site.css) get a single column of pictures in the page's own scroll. */
const NARROW = '(max-width: 639.98px)'

type Pan = { x: number; y: number }

/**
 * A clipping page's canvas: the pictures at fixed spots (lib/clippings/layout). While the set fits one frame
 * (fitsFrame) the canvas sits still, as tall as its pictures, and the page scrolls as usual. Once it outgrows the
 * frame, the canvas fills the rest of the screen and the visitor pans the plane by grabbing it, with a trackpad or
 * wheel, or by tabbing to a picture. Either way, clicking a picture opens it (ClippingFocus).
 * Panning writes the plane's transform directly, so a drag never re-renders React. On a phone-narrow screen the
 * pictures are a single column instead (styles/clippings.css), and nothing pans.
 */
export default function ClippingCanvas({ clippings }: { clippings: Clipping[] }) {
  const rects = useMemo(() => packClippings(clippings.map((c) => tileSize(c))), [clippings])
  const box = useMemo(() => {
    const b = bounds(rects)
    return { ...b, minY: b.minY + PLANE_TOP, maxY: b.maxY + PLANE_TOP }
  }, [rects])
  const viewRef = useRef<HTMLDivElement>(null)
  const planeRef = useRef<HTMLDivElement>(null)
  const tileRefs = useRef<(HTMLButtonElement | null)[]>([])
  const pan = useRef<Pan>({ x: 0, y: 0 })
  const [focused, setFocused] = useState<{ index: number; closing: boolean } | null>(null)
  // Still until measured: most screens fit a small set, so the first paint rarely changes.
  const [panning, setPanning] = useState(false)

  const viewSize = () => {
    const v = viewRef.current!
    return { width: v.clientWidth, height: v.clientHeight }
  }

  const place = (p: Pan | null, glide = false) => {
    const plane = planeRef.current!
    pan.current = p ?? { x: 0, y: 0 }
    plane.classList.toggle('is-gliding', glide)
    plane.style.transform = p ? `translate3d(${p.x}px, ${p.y}px, 0)` : ''
  }

  const setPan = useCallback(
    (next: Pan, glide = false) => {
      if (!planeRef.current || !viewRef.current) return
      place(clampPan(next, box, viewSize()), glide)
    },
    [box],
  )

  // Pan only when the set outgrows one frame; re-checked as the window resizes. A set that fits sits where it was
  // laid out, nudged in from the canvas's edges if it would touch them. The single column never pans.
  useLayoutEffect(() => {
    const narrow = matchMedia(NARROW)
    const sync = () => {
      if (narrow.matches) {
        setPanning(false)
        place(null)
        return
      }
      const width = viewRef.current!.clientWidth
      const fits = fitsFrame(box, { width, height: window.innerHeight })
      setPanning(!fits)
      if (fits) place({ x: restingX(box, width), y: 0 })
    }
    sync()
    window.addEventListener('resize', sync)
    return () => window.removeEventListener('resize', sync)
  }, [box])

  // Panning: keep the pan valid, now that the canvas fills the screen and as the window resizes.
  useEffect(() => {
    if (!panning) return
    setPan(pan.current)
    const onResize = () => setPan(pan.current)
    window.addEventListener('resize', onResize)
    return () => window.removeEventListener('resize', onResize)
  }, [panning, setPan])

  // Focus moving to a picture can scroll this clipped box natively; the pan (or, sitting still, the page) does that
  // job instead.
  useEffect(() => {
    const view = viewRef.current!
    const onScroll = () => {
      view.scrollTop = 0
      view.scrollLeft = 0
    }
    view.addEventListener('scroll', onScroll)
    return () => view.removeEventListener('scroll', onScroll)
  }, [])

  // Grab to pan. Only once the pointer has moved does the canvas capture it, so a plain click still opens a
  // picture; after a pan, the click lands on the canvas itself (captured), which is silent and opens nothing.
  useEffect(() => {
    if (!panning) return
    const view = viewRef.current!
    let drag: { id: number; x: number; y: number; from: Pan; moved: boolean } | null = null
    let frame = 0
    let pending: Pan | null = null
    let justPanned = false

    const onDown = (e: PointerEvent) => {
      if (e.button !== 0 || drag) return
      drag = { id: e.pointerId, x: e.clientX, y: e.clientY, from: { ...pan.current }, moved: false }
    }
    const endDrag = () => {
      if (drag?.moved) view.classList.remove('is-grabbing')
      drag = null
    }
    const onMove = (e: PointerEvent) => {
      if (!drag || e.pointerId !== drag.id) return
      // The press ended somewhere this canvas never heard about (released outside it before the slop).
      if (e.buttons === 0) return endDrag()
      const dx = e.clientX - drag.x
      const dy = e.clientY - drag.y
      if (!drag.moved) {
        if (Math.hypot(dx, dy) < DRAG_SLOP) return
        drag.moved = true
        view.setPointerCapture(e.pointerId)
        view.classList.add('is-grabbing')
      }
      pending = { x: drag.from.x + dx, y: drag.from.y + dy }
      if (!frame)
        frame = requestAnimationFrame(() => {
          frame = 0
          if (pending) setPan(pending)
        })
    }
    const onUp = (e: PointerEvent) => {
      if (!drag || e.pointerId !== drag.id) return
      if (drag.moved) {
        justPanned = true
        setTimeout(() => (justPanned = false), 0)
        view.classList.remove('is-grabbing')
      }
      drag = null
    }
    const onClick = (e: MouseEvent) => {
      if (!justPanned) return
      e.preventDefault()
      e.stopPropagation()
    }
    // On a screen so short the page itself scrolls, wheel and touch go to the page rather than being trapped here.
    const syncPageScroll = () => {
      const scrolls = document.documentElement.scrollHeight > window.innerHeight
      view.toggleAttribute('data-page-scrolls', scrolls)
    }
    syncPageScroll()
    window.addEventListener('resize', syncPageScroll)
    // The page's load-in (styles/site.css) holds blocks 6px low, which overflows the page until it lands.
    document.addEventListener('animationend', syncPageScroll)
    const onWheel = (e: WheelEvent) => {
      if (e.ctrlKey) return // pinch zoom stays the browser's
      if (view.hasAttribute('data-page-scrolls')) return
      e.preventDefault()
      const unit = e.deltaMode === 1 ? LINE : e.deltaMode === 2 ? view.clientHeight : 1
      setPan({ x: pan.current.x - e.deltaX * unit, y: pan.current.y - e.deltaY * unit })
    }

    view.addEventListener('pointerdown', onDown)
    view.addEventListener('pointermove', onMove)
    view.addEventListener('pointerup', onUp)
    view.addEventListener('pointercancel', onUp)
    view.addEventListener('click', onClick, true)
    view.addEventListener('wheel', onWheel, { passive: false })
    window.addEventListener('pointerup', onUp)
    window.addEventListener('pointercancel', onUp)
    return () => {
      window.removeEventListener('resize', syncPageScroll)
      document.removeEventListener('animationend', syncPageScroll)
      window.removeEventListener('pointerup', onUp)
      window.removeEventListener('pointercancel', onUp)
      cancelAnimationFrame(frame)
      view.removeEventListener('pointerdown', onDown)
      view.removeEventListener('pointermove', onMove)
      view.removeEventListener('pointerup', onUp)
      view.removeEventListener('pointercancel', onUp)
      view.removeEventListener('click', onClick, true)
      view.removeEventListener('wheel', onWheel)
      view.removeAttribute('data-page-scrolls')
      view.classList.remove('is-grabbing')
    }
  }, [panning, setPan])

  /** Pan just enough to bring a keyboard-focused picture fully into view. */
  const reveal = (i: number) => {
    if (!panning) return
    const r = rects[i]
    const { width, height } = viewSize()
    const p = { ...pan.current }
    const left = width / 2 + r.x + p.x
    const top = PLANE_TOP + r.y + p.y
    if (left < FOCUS_PAD) p.x += FOCUS_PAD - left
    else if (left + r.w > width - FOCUS_PAD) p.x -= left + r.w - (width - FOCUS_PAD)
    if (top < FOCUS_PAD) p.y += FOCUS_PAD - top
    else if (top + r.h > height - FOCUS_PAD) p.y -= top + r.h - (height - FOCUS_PAD)
    if (p.x !== pan.current.x || p.y !== pan.current.y) setPan(p, !matchMedia('(prefers-reduced-motion: reduce)').matches)
  }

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
      ref={viewRef}
      className="clip-canvas"
      data-sound="none"
      data-pan={panning ? '' : undefined}
      style={{ ['--clip-height' as string]: `${box.maxY + STILL_BOTTOM}px` }}
    >
      <div ref={planeRef} className="clip-plane">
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
              onFocus={(e) => e.currentTarget.matches(':focus-visible') && reveal(i)}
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
