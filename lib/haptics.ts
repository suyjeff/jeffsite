import type { WebHaptics, defaultPatterns } from 'web-haptics'
import type { Cue } from './sound'

/**
 * A light haptic under each interaction sound, on top of web-haptics. Only lib/sound.ts plays these, right as a cue
 * sounds, so what's felt can't drift from what's heard, and turning sound off turns both off.
 *
 * Every cue is one strike, so each gets one pulse, weighted like its sound: short and crisp for clicks, longer and
 * softer for the ones that swell in. Android plays them through the Vibration API. iPhones have none, so web-haptics
 * ticks a hidden switch instead: the same tick for every cue, and only on iOS versions that let a script do it.
 */
const PULSES: Partial<Record<Cue, keyof typeof defaultPatterns>> = {
  tap: 'light',
  select: 'light',
  type: 'rigid',
  toggle: 'rigid',
  open: 'soft',
  navigate: 'soft',
  loading: 'soft',
  error: 'medium',
  attention: 'medium',
  success: 'medium',
  // No `count`: it only sounds under a mouse.
}

let device: WebHaptics | null = null
let loading: Promise<void> | null = null

export const haptics = {
  /** Load web-haptics, on touch screens only. Safe to repeat. */
  init(): Promise<void> {
    if (!loading) {
      if (!window.matchMedia?.('(pointer: coarse)').matches) return Promise.resolve()
      loading = import('web-haptics')
        .then((m) => {
          device = new m.WebHaptics()
        })
        .catch(() => {
          // No haptics is fine; let a later init try again.
          loading = null
        })
    }
    return loading
  },

  /** `subtle`: the lightest pulse, for a cue played quietly. */
  play(cue: Cue, { subtle = false } = {}) {
    const pulse = PULSES[cue]
    if (device && pulse) void device.trigger(subtle ? 'light' : pulse)
  },
}
