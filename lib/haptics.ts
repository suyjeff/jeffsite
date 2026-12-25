import type { Cue } from './sound'

/**
 * A light haptic with each interaction sound, the way the fantasy tool does it. Follows the sound setting.
 *
 * Android: lib/sound.ts vibrates as each cue plays, with the patterns below.
 *
 * iPhone: there is no Vibration API, and iOS plays its one system tick only when a real finger lands on an
 * <input type="checkbox" switch>, never when code clicks one. So each control that sounds carries a see-through
 * switch (components/site/HapticSwitch.tsx). What no switch can be under stays silent there: the time machine's drag,
 * and a tap on the page itself.
 */

/** Milliseconds on, off, on… No `count`: it only sounds under a mouse. */
const PATTERNS: Partial<Record<Cue, number[]>> = {
  type: [7],
  select: [7],
  toggle: [9],
  tap: [11],
  open: [11],
  navigate: [11],
  loading: [11],
  attention: [11],
  success: [8, 82, 14],
  error: [12, 98, 12, 98, 12],
}
const SUBTLE = [7]

const touchScreen = () => !!window.matchMedia?.('(pointer: coarse)').matches
const vibrates = () => typeof navigator.vibrate === 'function'

/** Whether a haptic has to come from a switch under the finger: a touch screen with no Vibration API (an iPhone). */
export const needsSwitch = () => touchScreen() && !vibrates()

/** `subtle`: the lightest pulse, for a cue played quietly. */
export function vibrateFor(cue: Cue, { subtle = false } = {}) {
  const pattern = PATTERNS[cue]
  if (pattern && touchScreen() && vibrates()) navigator.vibrate(subtle ? SUBTLE : pattern)
}
