import React, { useEffect, useRef } from 'react'
import { srcSet, type PictureClipping } from '../../lib/clippings'

export const prefersReducedMotion = () =>
  typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * A clipping's picture at `width` CSS px: the still, the animated WebP, or the MP4 (muted, looping, playing only
 * while on screen, and not at all with reduced motion, where its first frame stands in). Decorative: the
 * button or dialog around it carries the alt text.
 */
export default function ClippingMedia({
  clipping,
  width,
  eager,
  still,
  sizes,
  className = 'clip-media',
}: {
  clipping: PictureClipping
  width: number
  /** Load now instead of when it nears the screen. */
  eager?: boolean
  /** Always the still, even for an animation (the fan-out on /thoughts). */
  still?: boolean
  /** The img's sizes, when its width changes with the screen (`width` by default). */
  sizes?: string
  className?: string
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

  if (video && !still) {
    return (
      <video
        ref={videoRef}
        className={className}
        src={video.src}
        poster={stills[stills.length - 1].src}
        muted
        loop
        playsInline
        preload={eager ? 'auto' : 'none'}
        aria-hidden
        width={width}
      />
    )
  }
  const variants = animated && !still ? animated : stills
  return (
    <img
      className={className}
      srcSet={srcSet(variants)}
      sizes={sizes ?? `${width}px`}
      src={variants[0].src}
      alt=""
      width={width}
      loading={eager ? 'eager' : 'lazy'}
      decoding="async"
      draggable={false}
    />
  )
}
