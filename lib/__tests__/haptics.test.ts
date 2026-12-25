import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('cuelume', () => ({ play: vi.fn(), setVolume: vi.fn() }))

import { prefs, resetPrefsForTests } from '../prefs'
import { sound } from '../sound'

const vibrate = vi.fn()
const touch = (matches: boolean) => vi.stubGlobal('matchMedia', () => ({ matches }))

beforeEach(async () => {
  localStorage.clear()
  resetPrefsForTests()
  vibrate.mockClear()
  Object.defineProperty(navigator, 'vibrate', { configurable: true, value: vibrate })
  touch(true)
  await sound.init()
})
afterEach(() => {
  delete (navigator as { vibrate?: unknown }).vibrate
  vi.unstubAllGlobals()
})

describe('haptics on Android', () => {
  it('vibrates once with each cue, lighter when the cue is subtle', () => {
    sound.play('toggle')
    expect(vibrate.mock.calls).toEqual([[[9]]])
    sound.play('error', { emphasis: 'subtle' })
    expect(vibrate).toHaveBeenLastCalledWith([7])
  })

  it('goes off with sound, except for the tap that turns it off', () => {
    prefs.set({ soundEnabled: false })
    sound.play('tap')
    expect(vibrate).not.toHaveBeenCalled()
    sound.play('toggle', { force: true })
    expect(vibrate).toHaveBeenCalledTimes(1)
  })

  it('stays out of hover cues and off devices without a touch screen', () => {
    sound.play('count')
    touch(false)
    sound.play('tap')
    expect(vibrate).not.toHaveBeenCalled()
  })
})
