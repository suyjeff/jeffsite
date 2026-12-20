import React, { useCallback, useEffect, useRef, useState } from 'react'
import { prefs, usePrefs } from '../../lib/prefs'
import { sound } from '../../lib/sound'
import { ToolboxIcon } from './icons'
import Meter from './Meter'
import Swatches from './Swatches'

/**
 * The toolbox: a button bottom right that reveals a vertical pill of tools above it.
 *
 *   hover the button     the pill shows while the pointer stays on the toolbox
 *   click the button     the pill stays (pinned) until the button is clicked again, something outside is, or Escape
 *   time machine         swaps the pill for the curved era meter
 *   sound                flips sound on and off
 *   widgets              disabled for now
 *   swatch               swaps the pill for the palette orbs
 *
 * Behaviour only. Geometry and motion are styles/toolbox.css; looks are styles/toolbox-skins.css ([data-era]).
 */

type Panel = 'meter' | 'swatch' | null

export default function Toolbox({ springIn }: { springIn: boolean }) {
  const { soundEnabled } = usePrefs()
  const rootRef = useRef<HTMLDivElement>(null)
  const [hover, setHover] = useState(false)
  const [pinned, setPinned] = useState(false)
  const [panel, setPanel] = useState<Panel>(null)
  const open = hover || pinned || panel !== null

  const closeAll = useCallback(() => {
    setHover(false)
    setPinned(false)
    setPanel(null)
  }, [])

  // Open: a press anywhere else lets it all go; Escape backs out one level (panel → pill → closed).
  useEffect(() => {
    if (!open) return
    const onDown = (e: PointerEvent) => {
      if (!rootRef.current?.contains(e.target as Node)) closeAll()
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return
      const root = rootRef.current
      const hadFocus = !!root?.contains(document.activeElement)
      if (panel) {
        const from = panel
        setPanel(null)
        setPinned(true)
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

  const holding = pinned || panel !== null
  const onButton = () => {
    if (holding) closeAll()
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
  const tab = pillOpen ? undefined : -1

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
          <li style={{ ['--i' as string]: 3 }}>
            <button
              type="button"
              className="tb-item"
              data-tool="meter"
              aria-label="Time machine"
              aria-haspopup="true"
              aria-expanded={panel === 'meter'}
              data-sound="navigate"
              tabIndex={tab}
              onClick={() => openPanel('meter')}
            >
              <ToolboxIcon name="clock" />
            </button>
          </li>
          <li style={{ ['--i' as string]: 2 }}>
            <button
              type="button"
              className="tb-item"
              aria-label="Sound"
              aria-pressed={soundEnabled}
              data-sound="none"
              tabIndex={tab}
              onClick={toggleSound}
            >
              <ToolboxIcon name={soundEnabled ? 'speaker' : 'speaker-x'} />
            </button>
          </li>
          <li style={{ ['--i' as string]: 1 }}>
            <button
              type="button"
              className="tb-item"
              aria-label="Widgets"
              aria-disabled="true"
              data-sound="error"
              tabIndex={tab}
            >
              <ToolboxIcon name="terminal" />
            </button>
          </li>
          <li style={{ ['--i' as string]: 0 }}>
            <button
              type="button"
              className="tb-item"
              data-tool="swatch"
              aria-label="Swatch"
              aria-haspopup="true"
              aria-expanded={panel === 'swatch'}
              data-sound="open"
              tabIndex={tab}
              onClick={() => openPanel('swatch')}
            >
              <ToolboxIcon name="swatches" />
            </button>
          </li>
        </ul>
      </div>

      <Meter open={panel === 'meter'} />
      <Swatches open={panel === 'swatch'} />

      <button
        type="button"
        className="tb-button"
        aria-label="Toolbox"
        aria-expanded={open}
        aria-controls="toolbox-tools"
        data-sound="toggle"
        data-sound-direction={holding ? 'back' : 'forward'}
        onClick={onButton}
      >
        <span className="tb-button-face" aria-hidden="true" />
        <ToolboxIcon name="tools" className="tb-button-icon" />
      </button>
    </div>
  )
}
