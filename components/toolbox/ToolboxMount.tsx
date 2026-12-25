import { useEffect } from 'react'
import { useRouter } from 'next/router'
import { createSequenceDetector, isPageTyping } from '../../lib/keySequence'
import { prefs, usePrefs } from '../../lib/prefs'
import { sound } from '../../lib/sound'
import LensDefs from './LensDefs'
import Toolbox from './Toolbox'

/** Typed on the home page, unlocks the toolbox. No hint anywhere. */
export const SECRET = 'y2k'

// Only a fresh unlock springs; a returning visitor's button is simply there.
let justUnlocked = false

/** Springs the toolbox open for the first time, in y2k. Once it's unlocked, does nothing. */
export function unlockToolbox() {
  if (prefs.get().toolboxUnlocked) return
  justUnlocked = true
  prefs.set({ toolboxUnlocked: true, era: 'y2k' })
  // Read at play time, so it already sounds in y2k's material.
  sound.play('success')
}

/**
 * Renders inside SiteShell's `.toolbox-anchor` (a fixed, zero-size point at the button's centre, kept mounted
 * across navigation). Until the visitor types the secret on the home page, or taps "designer" in its intro
 * (pages/index.tsx, for phones), nothing shows; then the button springs up, sounds, and the era becomes y2k. The unlock is remembered (lib/prefs.ts).
 */
export default function ToolboxMount() {
  const { pathname } = useRouter()
  const { toolboxUnlocked, era } = usePrefs()

  useEffect(() => {
    if (toolboxUnlocked || pathname !== '/') return
    const detect = createSequenceDetector(SECRET)
    const onKey = (e: KeyboardEvent) => {
      if (isPageTyping(e) && detect(e.key)) unlockToolbox()
    }
    document.addEventListener('keydown', onKey)
    return () => document.removeEventListener('keydown', onKey)
  }, [toolboxUnlocked, pathname])

  return (
    <>
      {era === 'liquid-glass' && <LensDefs />}
      {toolboxUnlocked && <Toolbox springIn={justUnlocked} />}
    </>
  )
}
