import { beforeEach, describe, expect, it, vi } from 'vitest'

const trigger = vi.hoisted(() => vi.fn())
vi.mock('web-haptics', () => ({
  WebHaptics: class {
    trigger = trigger
  },
}))
vi.mock('cuelume', () => ({ play: vi.fn(), setVolume: vi.fn() }))

const touch = (matches: boolean) => vi.stubGlobal('matchMedia', () => ({ matches }))

/** Fresh modules, since both libraries load once. */
async function load() {
  vi.resetModules()
  const [{ sound }, { haptics }, { prefs }] = await Promise.all([import('../sound'), import('../haptics'), import('../prefs')])
  await Promise.all([sound.init(), haptics.init()])
  return { sound, prefs }
}

beforeEach(() => {
  localStorage.clear()
  trigger.mockClear()
  touch(true)
})

describe('haptics', () => {
  it('pulses once with each cue, lighter when the cue is subtle', async () => {
    const { sound } = await load()
    sound.play('toggle')
    expect(trigger.mock.calls).toEqual([['rigid']])
    sound.play('error', { emphasis: 'subtle' })
    expect(trigger).toHaveBeenLastCalledWith('light')
  })

  it('goes off with sound, except for the tap that turns it off', async () => {
    const { sound, prefs } = await load()
    prefs.set({ soundEnabled: false })
    sound.play('tap')
    expect(trigger).not.toHaveBeenCalled()
    sound.play('toggle', { force: true })
    expect(trigger).toHaveBeenCalledTimes(1)
  })

  it('stays out of hover cues and off devices without a touch screen', async () => {
    const { sound } = await load()
    sound.play('count')
    touch(false)
    ;(await load()).sound.play('tap')
    expect(trigger).not.toHaveBeenCalled()
  })
})
