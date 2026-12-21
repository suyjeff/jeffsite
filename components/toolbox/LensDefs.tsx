import React, { useEffect } from 'react'

/**
 * Liquid glass's lensing: an SVG displacement filter that bends the backdrop near a glass element's edges, used as
 * `backdrop-filter: url(#tb-lens) …`. Only Chromium renders SVG filters in backdrop-filter, so the filter is
 * mounted and `data-lens` set on <html> only there; elsewhere the glass skins fall back to blur, saturation and
 * their specular highlights.
 *
 * The map is neutral grey in the middle (no displacement) with red rising left→right and blue top→bottom at the
 * rim, stretched to each element's box: edges pull the backdrop inward, like the curved rim of a lens.
 */

const MAP = `data:image/svg+xml,${encodeURIComponent(
  `<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100" preserveAspectRatio="none">` +
    `<defs><linearGradient id="r" x2="1"><stop offset="0" stop-color="#000"/><stop offset="1" stop-color="#f00"/></linearGradient>` +
    `<linearGradient id="b" y2="1" x2="0"><stop offset="0" stop-color="#000"/><stop offset="1" stop-color="#00f"/></linearGradient>` +
    `<filter id="s" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="7"/></filter></defs>` +
    `<rect width="100" height="100" fill="#000"/>` +
    `<rect width="100" height="100" fill="url(#r)"/>` +
    `<rect width="100" height="100" fill="url(#b)" style="mix-blend-mode:screen"/>` +
    `<rect x="14" y="14" width="72" height="72" rx="36" fill="#808080" filter="url(#s)"/>` +
    `</svg>`,
)}`

export const isChromium = () =>
  typeof navigator !== 'undefined' &&
  !!(navigator as Navigator & { userAgentData?: { brands?: { brand: string }[] } }).userAgentData?.brands?.some(
    (b) => b.brand === 'Chromium',
  )

export default function LensDefs() {
  const [on, setOn] = React.useState(false)
  useEffect(() => {
    if (!isChromium()) return
    setOn(true)
    const root = document.documentElement
    root.setAttribute('data-lens', '')
    return () => root.removeAttribute('data-lens')
  }, [])
  if (!on) return null
  return (
    <svg width="0" height="0" style={{ position: 'absolute' }} aria-hidden="true" focusable="false">
      <filter
        id="tb-lens"
        x="0"
        y="0"
        width="1"
        height="1"
        primitiveUnits="objectBoundingBox"
        colorInterpolationFilters="sRGB"
      >
        <feImage href={MAP} x="0" y="0" width="1" height="1" preserveAspectRatio="none" result="map" />
        <feDisplacementMap in="SourceGraphic" in2="map" scale="-0.18" xChannelSelector="R" yChannelSelector="B" />
      </filter>
    </svg>
  )
}
