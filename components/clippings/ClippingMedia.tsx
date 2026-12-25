import { useEffect, useRef } from 'react'
import { srcSet, type PictureClipping } from '../../lib/clippings'

export const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * A clipping's picture at `width` CSS px: the still, the animated WebP, or the MP4 (muted, looping, playing only
 * while on screen, and not at all with reduced motion, where its first frame stands in). Decorative: the
 * button around it carries the alt text.
 */
export default function ClippingMedia({
  clipping,
  sizes,
}: {
  clipping: PictureClipping
  /** The img's sizes: its width changes with the screen. */
  sizes: string
}) {
  const videoRef = useRef<HTMLVideoElement>(null)
  const { video, animated, stills } = clipping

  useEffect(() => {
    const el = videoRef.current
    if (!el || prefersReducedMotion()) return
    const io = new IntersectionObserver(
      ([entry]) => {
        if (entry.isIntersecting) void el.play().catch(() => {})
        else el.pause()
      },
      { rootMargin: '200px' },
    )
    io.observe(el)
    return () => io.disconnect()
  }, [])

  if (video) {
    return (
      <video
        ref={videoRef}
        className="clip-media"
        src={video.src}
        poster={stills[stills.length - 1].src}
        muted
        loop
        playsInline
        preload="none"
        aria-hidden
      />
    )
  }
  const variants = animated ?? stills
  return (
    <img
      className="clip-media"
      srcSet={srcSet(variants)}
      sizes={sizes}
      src={variants[0].src}
      alt=""
      loading="lazy"
      decoding="async"
      draggable={false}
    />
  )
}
