import { useEffect, useRef } from 'react'
import { PALETTES, prefs, TYPEFACES, usePrefs, type Palette, type Typeface } from '../../lib/prefs'
import HapticSwitch from '../site/HapticSwitch'
import { fanPositions } from './geometry'

/** Accessible names only; the orbs themselves carry no label. */
const PALETTE_NAMES: Record<Palette, string> = {
  mauve: 'Mauve',
  'xbox-neon': 'Xbox neon',
  pinkpantheress: 'PinkPantheress',
  'rose-pine-moon': 'Rosé Pine Moon',
}

/** Each typeface's orb: its name for screen readers, and the palette whose colours suit it. */
const FACES: Record<Typeface, { name: string; palette: Palette }> = {
  lars: { name: 'Lars', palette: 'mauve' },
  'geist-mono': { name: 'Geist Mono', palette: 'xbox-neon' },
  blanco: { name: 'Blanco', palette: 'pinkpantheress' },
  monolisa: { name: 'MonoLisa', palette: 'rose-pine-moon' },
}

type Orb = { name: string; palette: Palette; typeface?: Typeface; current: boolean; pick: () => void }

/** A panel of orbs, flying out from the toolbox button onto the arc. */
function Orbs({ open, label, orbs }: { open: boolean; label: string; orbs: Orb[] }) {
  const ref = useRef<HTMLDivElement>(null)
  const spots = fanPositions(orbs.length)

  // Opening it from the keyboard lands on the current orb (or the first).
  useEffect(() => {
    if (!open || !document.activeElement?.closest('.tb')) return
    const current = ref.current?.querySelector<HTMLElement>('[aria-pressed="true"]')
    ;(current ?? ref.current?.querySelector<HTMLElement>('.tb-orb'))?.focus({ preventScroll: true })
  }, [open])

  return (
    <div ref={ref} className="tb-swatches" data-open={open ? '' : undefined} role="group" aria-label={label}>
      {orbs.map((orb, i) => (
        <button
          key={orb.name}
          type="button"
          className="tb-orb"
          data-palette={orb.palette}
          data-typeface={orb.typeface}
          aria-label={orb.name}
          aria-pressed={orb.current}
          data-sound="toggle"
          tabIndex={open ? undefined : -1}
          style={{ ['--x' as string]: `${spots[i].x}px`, ['--y' as string]: `${spots[i].y}px`, ['--i' as string]: i }}
          onClick={orb.pick}
        >
          {orb.typeface && (
            <span className="tb-orb-glyph" aria-hidden="true">
              Aa
            </span>
          )}
          <HapticSwitch />
        </button>
      ))}
    </div>
  )
}

/** The swatch: one orb per palette. Picking one sets the palette for the whole site. */
export function Swatches({ open }: { open: boolean }) {
  const { palette } = usePrefs()
  const orbs = PALETTES.map((p) => ({ name: PALETTE_NAMES[p], palette: p, current: palette === p, pick: () => prefs.set({ palette: p }) }))
  return <Orbs open={open} label="Colour themes" orbs={orbs} />
}

/** The typeface changer: each orb wears the palette that fits it and an "Aa" in its own face; only the font changes. */
export function Typefaces({ open }: { open: boolean }) {
  const { typeface } = usePrefs()
  const orbs = TYPEFACES.map((t) => ({ ...FACES[t], typeface: t, current: typeface === t, pick: () => prefs.set({ typeface: t }) }))
  return <Orbs open={open} label="Typefaces" orbs={orbs} />
}
