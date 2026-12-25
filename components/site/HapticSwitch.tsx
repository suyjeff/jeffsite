import { useCallback, useSyncExternalStore } from 'react'
import { needsSwitch } from '../../lib/haptics'
import { prefs } from '../../lib/prefs'

/**
 * What an iPhone needs under the finger to play a control's haptic (see lib/haptics.ts): a see-through switch over the
 * whole control, rendered as its last child. The finger lands on the switch, iOS ticks as it toggles, and the switch
 * hands the tap on by clicking the control once. Renders nothing on other devices, or with sound off.
 */
export default function HapticSwitch({ always = false }: { /** Even with sound off, for the button that turns it on. */ always?: boolean }) {
  const on = useSyncExternalStore(
    prefs.subscribe,
    () => needsSwitch() && (always || prefs.get().soundEnabled),
    () => false,
  )
  const ref = useCallback((input: HTMLInputElement | null) => {
    if (!input) return
    input.addEventListener('input', stop)
    input.addEventListener('change', handOff)
    return () => {
      input.removeEventListener('input', stop)
      input.removeEventListener('change', handOff)
    }
  }, [])
  if (!on) return null
  return <input ref={ref} type="checkbox" {...SWITCH} className="haptic-switch" tabIndex={-1} aria-hidden="true" />
}

// React has no `switch` prop.
const SWITCH = { switch: '' } as Record<string, string>

const stop = (e: Event) => e.stopPropagation()

/** On `change`, not `click`, so the switch has finished its own click even if the control then takes itself away. */
function handOff(e: Event) {
  e.stopPropagation()
  const input = e.currentTarget as HTMLInputElement
  input.blur()
  input.parentElement?.click()
}

// The switch's own click isn't a second tap: stopped at the window, before the sound listener or React hears it. It
// still toggles.
if (typeof window !== 'undefined') {
  window.addEventListener(
    'click',
    (e) => {
      if (e.target instanceof HTMLInputElement && e.target.classList.contains('haptic-switch')) e.stopPropagation()
    },
    true,
  )
}
