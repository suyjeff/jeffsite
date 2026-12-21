import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import type { Clipping } from '../../lib/clippings'
import { bounds, clampPan, packClippings, tileSize } from '../../lib/clippings/layout'
import ClippingMedia from './ClippingMedia'
import ClippingFocus from './ClippingFocus'

/** How far the pointer moves before a press becomes a pan (and stops being a click on a picture). */
const DRAG_SLOP = 4
/** Room kept between a keyboard-focused picture and the canvas's edge when it's panned into view. */
const FOCUS_PAD = 40
const LINE = 16
/** The plane's top sits this far into the canvas (styles/clippings.css), so pictures begin 40px under the text. */
const PLANE_TOP = 24

type Pan = { x: number; y: number }

/**
 * A clipping page's canvas: the pictures at fixed spots (lib/clippings/layout), on a plane the visitor pans by
 * grabbing it, with a trackpad or wheel, or by tabbing to a picture. Clicking a picture opens it (ClippingFocus).
 * Panning writes the plane's transform directly, so a drag never re-renders React.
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

  const viewSize = () => {
    const v = viewRef.current!
    return { width: v.clientWidth, height: v.clientHeight }
  }

  const setPan = useCallback(
    (next: Pan, glide = false) => {
      const plane = planeRef.current
      if (!plane || !viewRef.current) return
      pan.current = clampPan(next, box, viewSize())
      plane.classList.toggle('is-gliding', glide)
      plane.style.transform = `translate3d(${pan.current.x}px, ${pan.current.y}px, 0)`
    },
    [box],
  )

  // Keep the pan valid as the window resizes.
  useEffect(() => {
    const onResize = () => setPan(pan.current)
    window.addEventListener('resize', onResize)
    return () => window.removeEventListener('resize', onResize)
  }, [setPan])

  // Grab to pan. Only once the pointer has moved does the canvas capture it, so a plain click still opens a
  // picture; after a pan, the click lands on the canvas itself (captured), which is silent and opens nothing.
  useEffect(() => {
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
    const onWheel = (e: WheelEvent) => {
      if (e.ctrlKey) return // pinch zoom stays the browser's
      if (view.hasAttribute('data-page-scrolls')) return
      e.preventDefault()
      const unit = e.deltaMode === 1 ? LINE : e.deltaMode === 2 ? view.clientHeight : 1
      setPan({ x: pan.current.x - e.deltaX * unit, y: pan.current.y - e.deltaY * unit })
    }
    // Focus moving to a picture can scroll this clipped box natively; the pan does that job instead.
    const onScroll = () => {
      view.scrollTop = 0
      view.scrollLeft = 0
    }

    view.addEventListener('pointerdown', onDown)
    view.addEventListener('pointermove', onMove)
    view.addEventListener('pointerup', onUp)
    view.addEventListener('pointercancel', onUp)
    view.addEventListener('click', onClick, true)
    view.addEventListener('wheel', onWheel, { passive: false })
    view.addEventListener('scroll', onScroll)
    window.addEventListener('pointerup', onUp)
    window.addEventListener('pointercancel', onUp)
    return () => {
      window.removeEventListener('resize', syncPageScroll)
      window.removeEventListener('pointerup', onUp)
      window.removeEventListener('pointercancel', onUp)
      cancelAnimationFrame(frame)
      view.removeEventListener('pointerdown', onDown)
      view.removeEventListener('pointermove', onMove)
      view.removeEventListener('pointerup', onUp)
      view.removeEventListener('pointercancel', onUp)
      view.removeEventListener('click', onClick, true)
      view.removeEventListener('wheel', onWheel)
      view.removeEventListener('scroll', onScroll)
    }
  }, [setPan])

  /** Pan just enough to bring a keyboard-focused picture fully into view. */
  const reveal = (i: number) => {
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
    <div ref={viewRef} className="clip-canvas" data-sound="none">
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
              style={{ left: r.x, top: r.y, width: r.w, height: r.h, backgroundColor: c.color, backgroundImage: `url(${c.lqip})` }}
              // Clicking the same picture while it's closing sends it back up; any other opens fresh.
              onClick={() => setFocused({ index: i, closing: false })}
              onFocus={(e) => e.currentTarget.matches(':focus-visible') && reveal(i)}
            >
              <ClippingMedia clipping={c} width={r.w} />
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
