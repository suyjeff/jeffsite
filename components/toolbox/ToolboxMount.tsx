import React, { useEffect, useState } from 'react'
import { useRouter } from 'next/router'
import { createSequenceDetector, isPageTyping } from '../../lib/keySequence'
import { prefs, usePrefs } from '../../lib/prefs'
import { sound } from '../../lib/sound'
import LensDefs from './LensDefs'
import Toolbox from './Toolbox'

/** Typed on the home page, unlocks the toolbox. No hint anywhere. */
export const SECRET = 'y2k'

/**
 * Renders inside SiteShell's `.toolbox-anchor` (a fixed, zero-size point at the button's centre, kept mounted
 * across navigation). Until the visitor types the secret on the home page, nothing shows; then the button
 * springs up, sounds, and the era becomes y2k. The unlock is remembered (lib/prefs.ts).
 */
export default function ToolboxMount() {
  const { pathname } = useRouter()
  const { toolboxUnlocked, era } = usePrefs()
  // Only a fresh unlock springs; a returning visitor's button is simply there.
  const [justUnlocked, setJustUnlocked] = useState(false)

  useEffect(() => {
    if (toolboxUnlocked || pathname !== '/') return
    const detect = createSequenceDetector(SECRET)
    const onKey = (e: KeyboardEvent) => {
      if (!isPageTyping(e) || !detect(e.key)) return
      prefs.set({ toolboxUnlocked: true, era: 'y2k' })
      setJustUnlocked(true)
      // Read at play time, so it already sounds in y2k's material.
      sound.play('success')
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
