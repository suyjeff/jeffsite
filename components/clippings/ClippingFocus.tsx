import React, { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { srcSet, type CardClipping, type Clipping, type PictureClipping } from '../../lib/clippings'
import { BASE_WIDTH, CARD_PADDING, FOCUS_WIDTH, formatAdded } from '../../lib/clippings/layout'
import ClippingCard from './ClippingCard'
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
/** A card's frame also has how much its text is enlarged, and whether it's too long for the screen and scrolls. */
type CardFrame = Frame & { k: number; scrolls: boolean }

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

function pictureFrame(c: PictureClipping): Frame {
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
  return { ...place(width, height, room), width, height }
}

/** Centred on the screen, nudged up if the text underneath wouldn't fit. */
function place(width: number, height: number, room: number): { left: number; top: number } {
  const top = Math.max(EDGE, Math.min((window.innerHeight - height) / 2, window.innerHeight - EDGE - room - height))
  return { left: Math.round((window.innerWidth - width) / 2), top: Math.round(top) }
}

/**
 * A card grows like a picture, but its padding stays put: the text grows by exactly as much as the room inside the
 * padding, so its lines break where they did on the canvas. A long one grows less to fit the screen, but never sets
 * smaller than it was there: past that it scrolls.
 */
function cardFrame(c: Clipping, tile: HTMLElement): CardFrame {
  const base = parseFloat(getComputedStyle(tile).width)
  const padding = CARD_PADDING * 2
  const widthAt = (k: number) => (base - padding) * k + padding
  const widest = (Math.min((base * FOCUS_WIDTH) / BASE_WIDTH, window.innerWidth - EDGE * 2) - padding) / (base - padding)
  const roomAt = (k: number) => window.innerHeight - EDGE * 2 - textHeight(c, widthAt(k))
  const fit = Math.min(widest, (roomAt(widest) - padding) / (tile.offsetHeight - padding))
  const k = Math.max(Math.min(1, widest), fit)
  const width = widthAt(k)
  const natural = cardHeight(tile, width, k)
  const height = Math.min(natural, Math.max(120, roomAt(k)))
  return { ...place(width, height, textHeight(c, width)), width, height, k, scrolls: natural > height + 1 }
}

/** How tall the tile's card sets at this width and enlargement, laid out off-screen like textHeight. */
function cardHeight(tile: HTMLElement, width: number, k: number): number {
  const probe = document.createElement('div')
  probe.className = 'clip-focus'
  probe.setAttribute('aria-hidden', 'true')
  probe.style.cssText = `visibility:hidden;pointer-events:none;inset:auto;left:-9999px;top:0;width:${width}px`
  probe.style.setProperty('--k', String(k))
  probe.append(tile.querySelector('.clip-card')!.cloneNode(true))
  document.body.append(probe)
  const h = probe.getBoundingClientRect().height
  probe.remove()
  return Math.ceil(h)
}

/**
 * The focus view: a shade over the page, the picture or card grown from its tile to the middle of the screen, and
 * its caption and date underneath. Everything moves on the compositor (transform and opacity only), as Web
 * Animations, so closing (click anywhere but a card's link, Escape) just reverses them from wherever they are, even mid-open.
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
  const [frame, setFrame] = useState<Frame | CardFrame | null>(null)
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
    return { src: clipping.kind === 'picture' ? clipping.stills[0].src : '', time: 0 }
  })

  useLayoutEffect(() => {
    const measure = () => setFrame(clipping.kind === 'picture' ? pictureFrame(clipping) : cardFrame(clipping, tile))
    measure()
    window.addEventListener('resize', measure)
    return () => window.removeEventListener('resize', measure)
  }, [clipping, tile])

  // Open: once the frame is laid out, run the animations from the tile.
  useLayoutEffect(() => {
    if (!frame || anims.current.length) return
    const t = tile.getBoundingClientRect()
    const timing: KeyframeAnimationOptions = { duration: DURATION, easing: EASING, fill: 'both' }
    const fade = [{ opacity: 0 }, { opacity: 1 }]
    const from = (scale: string) => [
      { transform: `translate(${t.left - frame.left}px, ${t.top - frame.top}px) scale(${scale})` },
      { transform: 'translate(0px, 0px) scale(1)' },
    ]
    const pic = picRef.current!
    const face = pic.querySelector('.clip-focus-face')
    const body = pic.querySelector('.clip-focus-body')
    const fly = prefersReducedMotion()
      ? [pic.animate(fade, timing)]
      : face && body
        ? // The box and the text inside its padding each grow at their own rate, so the padding holds all the way.
          [
            face.animate(from(`${t.width / frame.width}, ${t.height / frame.height}`), timing),
            body.animate(from(`${(t.width - CARD_PADDING * 2) / (frame.width - CARD_PADDING * 2)}`), timing),
          ]
        : [pic.animate(from(`${t.width / frame.width}`), timing)]
    anims.current = [
      shadeRef.current!.animate(fade, timing),
      ...fly,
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
      if (e.key !== 'Tab') return
      // Focus stays in here until it closes: on a card's link and the card itself if it scrolls, or on the view.
      e.preventDefault()
      const stops = Array.from(rootRef.current!.querySelectorAll<HTMLElement>('a[href], [tabindex="0"]'))
      const at = stops.indexOf(document.activeElement as HTMLElement)
      const next = at < 0 ? (e.shiftKey ? stops.length - 1 : 0) : (at + (e.shiftKey ? -1 : 1) + stops.length) % stops.length
      stops[next]?.focus()
    }
    document.addEventListener('keydown', onKey)
    return () => document.removeEventListener('keydown', onKey)
  }, [onClose])

  const onClick = (e: React.MouseEvent) => {
    // A card's link goes to its site, and dragging over a snippet to select it isn't a click.
    const selection = window.getSelection()
    const selecting = selection && !selection.isCollapsed && rootRef.current!.contains(selection.anchorNode)
    if ((e.target as Element).closest('a[href]') || selecting) return
    onClose()
  }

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
      onClick={onClick}
    >
      <div ref={shadeRef} className="clip-shade" />
      {frame ? (
        <>
          {clipping.kind === 'picture' ? (
            <div ref={picRef} className="clip-focus-pic" style={{ ...frame, backgroundColor: clipping.color }}>
              <FocusPicture clipping={clipping} base={base} width={frame.width} />
            </div>
          ) : (
            <FocusCard ref={picRef} clipping={clipping} frame={frame as CardFrame} />
          )}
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

/** The tile's own image or first frame, with the sharper picture (or the video) fading in over it once it's ready. */
function FocusPicture({
  clipping,
  base,
  width,
}: {
  clipping: PictureClipping
  base: { src: string; time: number }
  width: number
}) {
  const [sharp, setSharp] = useState(false)
  return (
    <>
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
          sizes={`${width}px`}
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
    </>
  )
}

/** The card's box and its text, apart so they can grow separately. One that scrolls opens at the size it was, whole. */
const FocusCard = React.forwardRef<HTMLDivElement, { clipping: CardClipping; frame: CardFrame }>(
  ({ clipping, frame: { k, scrolls, ...box } }, ref) => (
    <div
      ref={ref}
      className={clipping.kind === 'link' ? 'clip-focus-pic clip-card-link' : 'clip-focus-pic'}
      data-scrolls={scrolls ? '' : undefined}
      {...(scrolls ? { tabIndex: 0, role: 'region', 'aria-label': clipping.alt } : {})}
      style={{ ...box, ['--k' as string]: k }}
    >
      {scrolls ? (
        <ClippingCard clipping={clipping} />
      ) : (
        <>
          <div className="clip-focus-face" />
          <div className="clip-focus-body">
            <ClippingCard clipping={clipping} />
          </div>
        </>
      )}
    </div>
  ),
)
FocusCard.displayName = 'FocusCard'
