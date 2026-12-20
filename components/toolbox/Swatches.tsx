import React, { useEffect, useRef } from 'react'
import { PALETTES, prefs, usePrefs, type Palette } from '../../lib/prefs'
import { fanPositions } from './geometry'

/** Accessible names only; the orbs themselves carry no label. */
const PALETTE_NAMES: Record<Palette, string> = {
  mauve: 'Mauve',
  'xbox-neon': 'Xbox neon',
  pinkpantheress: 'PinkPantheress',
  'rose-pine-moon': 'Rosé Pine Moon',
}

const SPOTS = fanPositions(PALETTES.length)

/**
 * The swatch's orbs: one per palette, flying out from the toolbox button onto the arc. Each is the button's
 * treatment with just the palette's gradient. Picking one sets the palette for the whole site.
 */
export default function Swatches({ open }: { open: boolean }) {
  const { palette } = usePrefs()
  const ref = useRef<HTMLDivElement>(null)

  // Opening it from the keyboard lands on the current palette (or the first).
  useEffect(() => {
    if (!open || !document.activeElement?.closest('.tb')) return
    const current = ref.current?.querySelector<HTMLElement>('[aria-pressed="true"]')
    ;(current ?? ref.current?.querySelector<HTMLElement>('.tb-orb'))?.focus({ preventScroll: true })
  }, [open])

  return (
    <div ref={ref} className="tb-swatches" data-open={open ? '' : undefined} role="group" aria-label="Colour themes">
      {PALETTES.map((p, i) => (
        <button
          key={p}
          type="button"
          className="tb-orb"
          data-palette={p}
          aria-label={PALETTE_NAMES[p]}
          aria-pressed={palette === p}
          data-sound="toggle"
          tabIndex={open ? undefined : -1}
          style={{ ['--x' as string]: `${SPOTS[i].x}px`, ['--y' as string]: `${SPOTS[i].y}px`, ['--i' as string]: i }}
          onClick={() => prefs.set({ palette: p })}
        />
      ))}
    </div>
  )
}
