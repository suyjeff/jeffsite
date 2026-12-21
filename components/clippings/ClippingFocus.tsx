import React, { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { srcSet, type Clipping } from '../../lib/clippings'
import { FOCUS_WIDTH, formatAdded } from '../../lib/clippings/layout'
import { prefersReducedMotion } from './ClippingMedia'

/** Fast, and the same curve both ways: closing plays the opening backwards from wherever it is. */
const DURATION = 220
const EASING = 'cubic-bezier(0.2, 0, 0, 1)'
/** Closing is the system answering a click or Escape, so it runs a little quicker than opening (~175ms). */
const CLOSE_SPEED = 1.25
/** The gap between the picture and its caption (see .clip-focus-text's top below). */
const TEXT_GAP = 12
const EDGE = 24

type Frame = { left: number; top: number; width: number; height: number }

/** How tall the caption and date set at this width: laid out once, off-screen, with the real styles. */
function textHeight(c: Clipping, width: number): number {
  const probe = document.createElement('div')
  probe.className = 'clip-focus'
  probe.setAttribute('aria-hidden', 'true')
  probe.style.cssText = 'visibility:hidden;pointer-events:none;inset:auto;left:-9999px;top:0'
  const text = document.createElement('div')
  text.className = 'clip-focus-text'
  text.style.width = `${width}px`
  for (const [line, cls] of [
    [c.caption, ''],
    [`Added ${formatAdded(c.added)}`, 'clip-focus-date'],
  ] as const) {
    if (!line) continue
    const p = document.createElement('p')
    p.className = cls
    p.textContent = line
    text.append(p)
  }
  probe.append(text)
  document.body.append(probe)
  const h = text.getBoundingClientRect().height
  probe.remove()
  return Math.ceil(h) + TEXT_GAP
}

function frameFor(c: Clipping): Frame {
  const vw = window.innerWidth
  const vh = window.innerHeight
  const aspect = c.width / c.height
  const fit = (room: number) => Math.round(Math.min(FOCUS_WIDTH, vw - EDGE * 2, (vh - EDGE * 2 - room) * aspect))
  // The caption's height depends on the width, and the width on the room left for the caption: settle the two
  // in a few rounds (narrower text only gets taller, so this only ever shrinks the picture).
  let room = 0
  for (let i = 0; i < 3; i++) room = textHeight(c, fit(room))
  const width = fit(room)
  room = textHeight(c, width)
  const height = Math.round(width / aspect)
  // Centred on the screen, nudged up if the text underneath wouldn't fit.
  const top = Math.max(EDGE, Math.min((vh - height) / 2, vh - EDGE - room - height))
  return { left: Math.round((vw - width) / 2), top: Math.round(top), width, height }
}

/**
 * The focus view: a shade over the page, the picture grown from its tile to the middle of the screen, and its
 * caption and date underneath. Everything moves on the compositor (transform and opacity only), as Web
 * Animations, so closing (click anywhere, Escape) just reverses them from wherever they are, even mid-open.
 * The picture starts as the tile's own loaded image and the sharper one fades in over it once decoded.
 * Reduced motion: it all fades, nothing travels.
 */
export default function ClippingFocus({
  clipping,
  tile,
  closing,
  onClose,
  onClosed,
}: {
  clipping: Clipping
  tile: HTMLElement
  closing: boolean
  onClose: () => void
  onClosed: () => void
}) {
  const [frame, setFrame] = useState<Frame | null>(null)
  const [sharp, setSharp] = useState(false)
  const rootRef = useRef<HTMLDivElement>(null)
  const shadeRef = useRef<HTMLDivElement>(null)
  const picRef = useRef<HTMLDivElement>(null)
  const textRef = useRef<HTMLDivElement>(null)
  const anims = useRef<Animation[]>([])
  // What the tile is showing right now, so the picture is there from the first frame.
  const [base] = useState(() => {
    const media = tile.querySelector<HTMLImageElement | HTMLVideoElement>('img, video')
    if (media instanceof HTMLImageElement) return { src: media.currentSrc || media.src, time: 0 }
    if (media instanceof HTMLVideoElement) return { src: media.poster, time: media.currentTime }
    return { src: clipping.stills[0].src, time: 0 }
  })

  useLayoutEffect(() => {
    setFrame(frameFor(clipping))
    const onResize = () => setFrame(frameFor(clipping))
    window.addEventListener('resize', onResize)
    return () => window.removeEventListener('resize', onResize)
  }, [clipping])

  // Open: once the frame is laid out, run the animations from the tile.
  useLayoutEffect(() => {
    if (!frame || anims.current.length) return
    const t = tile.getBoundingClientRect()
    const timing: KeyframeAnimationOptions = { duration: DURATION, easing: EASING, fill: 'both' }
    const fade = [{ opacity: 0 }, { opacity: 1 }]
    const fly = prefersReducedMotion()
      ? fade
      : [
          {
            transform: `translate(${t.left - frame.left}px, ${t.top - frame.top}px) scale(${t.width / frame.width})`,
          },
          { transform: 'none' },
        ]
    anims.current = [
      shadeRef.current!.animate(fade, timing),
      picRef.current!.animate(fly, timing),
      textRef.current!.animate(fade, timing),
    ]
    rootRef.current!.focus({ preventScroll: true })
  }, [frame, tile])

  // Close (or re-open mid-close): play the same animations the other way from where they are.
  useEffect(() => {
    const list = anims.current
    if (!list.length) {
      // Closed before it ever drew: nothing to play back.
      if (closing) onClosed()
      return
    }
    for (const a of list) {
      const forward = (a.playbackRate ?? 1) > 0
      if (closing === forward) {
        a.reverse()
        a.updatePlaybackRate(closing ? -CLOSE_SPEED : 1)
      }
    }
    if (!closing) return
    // Re-opening (or switching pictures) runs this effect's cleanup, which must stop a late finish from closing it.
    let done = false
    const finish = () => {
      if (done) return
      done = true
      onClosed()
    }
    list[1].finished.then(finish, () => {})
    // A tab in the background doesn't run animations; don't leave the shade stuck.
    const fallback = setTimeout(finish, DURATION + 200)
    return () => {
      done = true
      clearTimeout(fallback)
    }
  }, [closing, onClosed])

  // Unmounting (another picture opened mid-close): drop the animations so nothing of this instance resolves late.
  useEffect(
    () => () => {
      for (const a of anims.current) a.cancel()
    },
    [],
  )

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose()
      // Nothing inside to tab to; keep focus here until it closes.
      else if (e.key === 'Tab') e.preventDefault()
    }
    document.addEventListener('keydown', onKey)
    return () => document.removeEventListener('keydown', onKey)
  }, [onClose])

  const added = `Added ${formatAdded(clipping.added)}`

  return createPortal(
    <div
      ref={rootRef}
      className="clip-focus"
      role="dialog"
      aria-modal="true"
      aria-label={clipping.alt}
      tabIndex={-1}
      data-closing={closing ? '' : undefined}
      onClick={onClose}
    >
      <div ref={shadeRef} className="clip-shade" />
      {frame ? (
        <>
          <div
            ref={picRef}
            className="clip-focus-pic"
            style={{ ...frame, backgroundColor: clipping.color }}
          >
            {base.src ? <img className="clip-focus-media" src={base.src} alt="" draggable={false} /> : null}
            {clipping.video ? (
              <video
                className="clip-focus-media"
                src={clipping.video.src}
                muted
                loop
                playsInline
                autoPlay={!prefersReducedMotion()}
                aria-hidden
                data-ready={sharp ? '' : undefined}
                onLoadedData={(e) => {
                  e.currentTarget.currentTime = base.time
                  setSharp(true)
                }}
              />
            ) : (
              <img
                className="clip-focus-media"
                srcSet={srcSet(clipping.animated ?? clipping.stills)}
                sizes={`${frame.width}px`}
                src={clipping.stills[clipping.stills.length - 1].src}
                alt=""
                draggable={false}
                data-ready={sharp ? '' : undefined}
                ref={(img) => {
                  if (img?.complete && img.naturalWidth && !sharp) setSharp(true)
                }}
                onLoad={(e) => {
                  e.currentTarget.decode().then(
                    () => setSharp(true),
                    () => setSharp(true),
                  )
                }}
              />
            )}
          </div>
          <div
            ref={textRef}
            className="clip-focus-text"
            style={{ left: frame.left, top: frame.top + frame.height + TEXT_GAP, width: frame.width }}
          >
            {clipping.caption ? <p>{clipping.caption}</p> : null}
            <p className="clip-focus-date">{added}</p>
          </div>
        </>
      ) : null}
    </div>,
    document.body,
  )
}
