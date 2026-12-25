import React, { useCallback, useEffect, useRef, useState } from 'react'
import { prefs, usePrefs } from '../../lib/prefs'
import { sound, type Cue } from '../../lib/sound'
import HapticSwitch from '../site/HapticSwitch'
import { ToolboxIcon, type ToolboxIconName } from './icons'
import Meter from './Meter'
import { Swatches, Typefaces } from './Orbs'
import ToolsMorph from './ToolsMorph'

/**
 * The toolbox: a button bottom right that reveals a vertical pill of tools above it.
 *
 *   hover the button     the pill shows while the pointer stays on the toolbox
 *   click the button     the pill stays (pinned) until the button is clicked again, something outside is, or Escape
 *   with a panel open    the button is an X: it, a press outside, or Escape goes back to the pinned pill
 *   time machine         swaps the pill for the curved era meter
 *   sound                flips sound on and off
 *   widgets              disabled for now
 *   typeface             swaps the pill for the typeface orbs
 *   swatch               swaps the pill for the palette orbs
 *
 * Behaviour only. Geometry and motion are styles/toolbox.css; looks are styles/toolbox-skins.css ([data-era]).
 */

type Panel = 'meter' | 'typeface' | 'swatch' | null
type ToolProps = React.ComponentProps<'button'> & { 'data-tool'?: string; 'data-sound': Cue | 'none' }

export default function Toolbox({ springIn }: { springIn: boolean }) {
  const { soundEnabled } = usePrefs()
  const rootRef = useRef<HTMLDivElement>(null)
  const [hover, setHover] = useState(false)
  const [pinned, setPinned] = useState(false)
  const [panel, setPanel] = useState<Panel>(null)
  const open = hover || pinned

  const closeAll = useCallback(() => {
    setHover(false)
    setPinned(false)
    setPanel(null)
  }, [])

  // Open: a press anywhere else backs out (panel → pill) or lets it all go; Escape backs out one level
  // (panel → pill → closed).
  useEffect(() => {
    if (!open) return
    const onDown = (e: PointerEvent) => {
      if (rootRef.current?.contains(e.target as Node)) return
      if (panel) setPanel(null)
      else closeAll()
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return
      const root = rootRef.current
      const hadFocus = !!root?.contains(document.activeElement)
      if (panel) {
        const from = panel
        setPanel(null)
        if (hadFocus) requestAnimationFrame(() => root?.querySelector<HTMLElement>(`[data-tool="${from}"]`)?.focus())
      } else {
        closeAll()
        if (hadFocus) root?.querySelector<HTMLElement>('.tb-button')?.focus()
      }
    }
    document.addEventListener('pointerdown', onDown)
    document.addEventListener('keydown', onKey)
    return () => {
      document.removeEventListener('pointerdown', onDown)
      document.removeEventListener('keydown', onKey)
    }
  }, [open, panel, closeAll])

  const onEnter = (e: React.PointerEvent) => {
    if (e.pointerType === 'mouse') setHover(true)
  }
  const onLeave = (e: React.PointerEvent) => {
    if (e.pointerType === 'mouse') setHover(false)
  }

  const onButton = () => {
    if (panel) setPanel(null)
    else if (pinned) closeAll()
    else setPinned(true)
  }

  const openPanel = (p: Exclude<Panel, null>) => {
    setPanel(p)
    setPinned(true)
  }

  const toggleSound = () => {
    const next = !soundEnabled
    // The click that turns sound off still answers; the one that turns it on is the first thing heard.
    sound.play('toggle', { force: true, direction: next ? 'forward' : 'back' })
    prefs.set({ soundEnabled: next })
  }

  const pillOpen = open && panel === null
  /** One row of the pill; `i` counts from the bottom, for the stagger. */
  const tool = (i: number, label: string, icon: ToolboxIconName, props: ToolProps) => (
    <li style={{ ['--i' as string]: i }}>
      <button type="button" className="tb-item" aria-label={label} tabIndex={pillOpen ? undefined : -1} {...props}>
        <ToolboxIcon name={icon} />
        <HapticSwitch always={label === 'Sound'} />
      </button>
    </li>
  )
  const opens = (p: Exclude<Panel, null>, sound: Cue): ToolProps => ({
    'data-tool': p,
    'aria-haspopup': true,
    'aria-expanded': panel === p,
    'data-sound': sound,
    onClick: () => openPanel(p),
  })

  return (
    <div
      ref={rootRef}
      className="tb"
      data-open={pillOpen ? '' : undefined}
      data-panel={panel ?? undefined}
      data-spring={springIn ? '' : undefined}
      onPointerEnter={onEnter}
      onPointerLeave={onLeave}
    >
      <div className="tb-pill" id="toolbox-tools" role="group" aria-label="Toolbox">
        <span className="tb-pill-surface" aria-hidden="true" />
        <ul className="tb-tools">
          {tool(4, 'Time machine', 'clock', opens('meter', 'navigate'))}
          {tool(3, 'Sound', soundEnabled ? 'speaker' : 'speaker-x', {
            'aria-pressed': soundEnabled,
            'data-sound': 'none',
            onClick: toggleSound,
          })}
          {tool(2, 'Widgets', 'terminal', { 'aria-disabled': true, 'data-sound': 'error' })}
          {tool(1, 'Typeface', 'typeface', opens('typeface', 'open'))}
          {tool(0, 'Swatch', 'swatches', opens('swatch', 'open'))}
        </ul>
      </div>

      <Meter open={panel === 'meter'} />
      <Typefaces open={panel === 'typeface'} />
      <Swatches open={panel === 'swatch'} />

      <button
        type="button"
        className="tb-button"
        aria-label={panel ? 'Close' : 'Toolbox'}
        aria-expanded={open}
        aria-controls="toolbox-tools"
        data-sound="toggle"
        data-sound-direction={pinned ? 'back' : 'forward'}
        onClick={onButton}
      >
        <span className="tb-button-face" aria-hidden="true" />
        {/* The tools morph into the X while a panel is open, and back. Under reduced motion the two static glyphs
            cross-fade instead (styles/toolbox.css shows one or the other). */}
        <span className="tb-button-glyph tb-button-glyph-morph" data-shown="">
          <ToolsMorph x={panel !== null} />
        </span>
        <span className="tb-button-glyph tb-button-glyph-static" data-shown={panel ? undefined : ''}>
          <ToolboxIcon name="tools" className="tb-button-icon" />
        </span>
        <span className="tb-button-glyph tb-button-glyph-static tb-button-glyph-x" data-shown={panel ? '' : undefined}>
          <ToolboxIcon name="x" className="tb-button-icon" />
        </span>
        <HapticSwitch />
      </button>
    </div>
  )
}
