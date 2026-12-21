import React, { useEffect, useRef } from 'react'
import { prefs, usePrefs, type Palette, type Typeface, TYPEFACES } from '../../lib/prefs'
import { fanPositions } from './geometry'

/** Each typeface's orb: its name for screen readers, and the palette whose colours suit it. */
const FACES: Record<Typeface, { name: string; palette: Palette }> = {
  lars: { name: 'Lars', palette: 'mauve' },
  'geist-mono': { name: 'Geist Mono', palette: 'xbox-neon' },
  blanco: { name: 'Blanco', palette: 'pinkpantheress' },
  monolisa: { name: 'MonoLisa', palette: 'rose-pine-moon' },
}

const SPOTS = fanPositions(TYPEFACES.length)

/**
 * The typeface changer's orbs: the swatch's orbs, one per typeface, each wearing the palette that fits it and an
 * "Aa" set in its own face. Picking one sets the site's font only; the palette stays as it is.
 */
export default function Typefaces({ open }: { open: boolean }) {
  const { typeface } = usePrefs()
  const ref = useRef<HTMLDivElement>(null)

  // Opening it from the keyboard lands on the current typeface.
  useEffect(() => {
    if (!open || !document.activeElement?.closest('.tb')) return
    ref.current?.querySelector<HTMLElement>('[aria-pressed="true"]')?.focus({ preventScroll: true })
  }, [open])

  return (
    <div ref={ref} className="tb-swatches tb-typefaces" data-open={open ? '' : undefined} role="group" aria-label="Typefaces">
      {TYPEFACES.map((t, i) => (
        <button
          key={t}
          type="button"
          className="tb-orb"
          data-palette={FACES[t].palette}
          data-typeface={t}
          aria-label={FACES[t].name}
          aria-pressed={typeface === t}
          data-sound="toggle"
          tabIndex={open ? undefined : -1}
          style={{ ['--x' as string]: `${SPOTS[i].x}px`, ['--y' as string]: `${SPOTS[i].y}px`, ['--i' as string]: i }}
          onClick={() => prefs.set({ typeface: t })}
        >
          <span className="tb-orb-glyph" aria-hidden="true">
            Aa
          </span>
        </button>
      ))}
    </div>
  )
}
