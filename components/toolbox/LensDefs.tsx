import React, { useEffect, useState } from 'react'
import { LENSES, lensMap, lensScale } from './lens'

/**
 * Liquid glass's refraction: one SVG displacement filter per glass shape (lens.ts), used by the skins as
 * `backdrop-filter: url(#lg-lens-…) …`. Only Chromium renders SVG filters in backdrop-filter. Safari says it
 * supports them, then drops the whole backdrop-filter, so this can't be an @supports: the filters are mounted and
 * `data-lens` set on <html> only in Chromium, and elsewhere the glass is the same without the bend.
 */

export const isChromium = () =>
  typeof navigator !== 'undefined' &&
  !!(navigator as Navigator & { userAgentData?: { brands?: { brand: string }[] } }).userAgentData?.brands?.some(
    (b) => b.brand === 'Chromium',
  )

/** The maps as images, drawn once: null where there's no canvas to draw them on. */
let maps: string[] | null = null
function drawMaps(): string[] | null {
  if (maps) return maps
  const canvas = document.createElement('canvas')
  const ctx = canvas.getContext('2d')
  if (!ctx) return null
  maps = LENSES.map((lens) => {
    const { width, height, data } = lensMap(lens)
    canvas.width = width
    canvas.height = height
    const image = ctx.createImageData(width, height)
    image.data.set(data)
    ctx.putImageData(image, 0, 0)
    return canvas.toDataURL()
  })
  return maps
}

export default function LensDefs() {
  const [hrefs, setHrefs] = useState<string[] | null>(null)
  useEffect(() => {
    if (isChromium()) setHrefs(drawMaps())
  }, [])
  // Only once the filters are in the page: a url() that points nowhere would drop the blur too.
  useEffect(() => {
    if (!hrefs) return
    const root = document.documentElement
    root.setAttribute('data-lens', '')
    return () => root.removeAttribute('data-lens')
  }, [hrefs])
  if (!hrefs) return null
  return (
    <svg width="0" height="0" style={{ position: 'absolute' }} aria-hidden="true" focusable="false">
      {LENSES.map((lens, i) => (
        // The map fills the filter's region, so it stretches with a pill that's still growing.
        <filter key={lens.id} id={lens.id} x="0" y="0" width="1" height="1" colorInterpolationFilters="sRGB">
          <feImage href={hrefs[i]} preserveAspectRatio="none" result="map" />
          <feDisplacementMap
            in="SourceGraphic"
            in2="map"
            scale={lensScale(lens)}
            xChannelSelector="R"
            yChannelSelector="G"
          />
        </filter>
      ))}
    </svg>
  )
}
