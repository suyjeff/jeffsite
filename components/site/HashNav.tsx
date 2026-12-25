import React, { useCallback, useEffect, useRef, useState } from 'react'
import Link from 'next/link'
import { useRouter } from 'next/router'
import { parentOf } from '../../lib/site'
import { Icon, type IconName } from './icons'
import BackMorph from './BackMorph'
import HapticSwitch from './HapticSwitch'

/**
 * The "#" in the left gutter, level with the page title.
 *
 * On the home page: hovering fills its square; resting there a moment extends the container downward into a
 * pill of the site's pages; clicking the "#" pins it open until it's clicked again, or something outside is.
 * On every other page it never expands: hovering morphs the "#" into a back arrow (BackMorph), and clicking goes
 * up a level.
 *
 * This file is behaviour only. Geometry is styles/hashnav.css, looks are styles/hashnav-skins.css ([data-era]).
 */

/** How long the pointer rests on the "#" before the nav extends. */
export const LONG_HOVER_MS = 300

const ITEMS: { href: string; label: string; icon: IconName; active: IconName }[] = [
  { href: '/about', label: 'About', icon: 'at', active: 'at-solid' },
  { href: '/projects', label: 'Projects', icon: 'cube', active: 'cube-solid' },
  { href: '/thoughts', label: 'Thoughts', icon: 'book-open', active: 'book-open-solid' },
]

const icons = (rest: IconName, active: IconName) => (
  <>
    <Icon name={rest} className="hashnav-icon" data-variant="rest" />
    <Icon name={active} className="hashnav-icon" data-variant="active" />
  </>
)

export default function HashNav() {
  const { pathname } = useRouter()
  const parent = parentOf(pathname)
  const navRef = useRef<HTMLElement>(null)
  const timer = useRef(0)
  // Open by hovering, and open by a click that holds it there, are separate: leaving only undoes the first.
  const [hoverOpen, setHoverOpen] = useState(false)
  const [pinned, setPinned] = useState(false)
  const open = hoverOpen || pinned

  const close = useCallback(() => {
    window.clearTimeout(timer.current)
    setHoverOpen(false)
    setPinned(false)
  }, [])

  useEffect(() => () => window.clearTimeout(timer.current), [])

  // Pinned open: a press anywhere else, or Escape, lets it go.
  useEffect(() => {
    if (!open) return
    const onDown = (e: PointerEvent) => {
      if (!navRef.current?.contains(e.target as Node)) close()
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return
      const hadFocus = navRef.current?.contains(document.activeElement)
      close()
      if (hadFocus) navRef.current?.querySelector<HTMLElement>('.hashnav-base')?.focus()
    }
    document.addEventListener('pointerdown', onDown)
    document.addEventListener('keydown', onKey)
    return () => {
      document.removeEventListener('pointerdown', onDown)
      document.removeEventListener('keydown', onKey)
    }
  }, [open, close])

  if (parent !== null) {
    return (
      <nav ref={navRef} className="hashnav" aria-label="Site" data-morph="">
        <span className="hashnav-surface" aria-hidden="true" />
        <Link href={parent} className="hashnav-item hashnav-base" aria-label="Back" data-sound="toggle">
          {/* The "#" morphs into the arrow; under reduced motion the two static drawings cross-fade instead. */}
          <BackMorph className="hashnav-icon" />
          {icons('hash', 'arrow-left-solid')}
          <HapticSwitch />
        </Link>
      </nav>
    )
  }

  const onEnter = (e: React.PointerEvent) => {
    if (e.pointerType !== 'mouse') return
    window.clearTimeout(timer.current)
    timer.current = window.setTimeout(() => setHoverOpen(true), LONG_HOVER_MS)
  }
  const onLeave = (e: React.PointerEvent) => {
    if (e.pointerType !== 'mouse') return
    window.clearTimeout(timer.current)
    setHoverOpen(false)
  }
  const onBaseClick = () => {
    window.clearTimeout(timer.current)
    if (pinned) {
      // Clicked again: let go, and don't spring back open just because the pointer is still here.
      close()
    } else {
      setPinned(true)
    }
  }

  return (
    <nav
      ref={navRef}
      className="hashnav"
      aria-label="Site"
      data-home=""
      data-open={open ? '' : undefined}
      onPointerEnter={onEnter}
      onPointerLeave={onLeave}
    >
      <span className="hashnav-surface" aria-hidden="true" />
      <button
        type="button"
        className="hashnav-item hashnav-base"
        aria-label="Pages"
        aria-expanded={open}
        aria-controls="hashnav-menu"
        data-sound="toggle"
        data-sound-direction={pinned ? 'back' : 'forward'}
        onClick={onBaseClick}
      >
        {icons('hash', 'hash-solid')}
        <HapticSwitch />
      </button>
      <ul id="hashnav-menu" className="hashnav-menu">
        {ITEMS.map((item, i) => (
          <li key={item.href} style={{ ['--i' as string]: i }}>
            <Link
              href={item.href}
              className="hashnav-item"
              aria-label={item.label}
              data-sound="select"
              tabIndex={open ? undefined : -1}
            >
              {icons(item.icon, item.active)}
              <HapticSwitch />
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  )
}
