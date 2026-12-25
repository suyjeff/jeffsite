import { act, cleanup, fireEvent, render } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prefs, resetPrefsForTests } from '../../../lib/prefs'
import HapticSwitch from '../HapticSwitch'

// jsdom has no Vibration API, so with a touch screen this is an iPhone.
const touch = (matches: boolean) => vi.stubGlobal('matchMedia', () => ({ matches }))
const find = () => document.querySelector<HTMLInputElement>('.haptic-switch')

beforeEach(() => {
  localStorage.clear()
  resetPrefsForTests()
  touch(true)
})
afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('HapticSwitch', () => {
  it('hands a tap to its control once, and nothing else hears the switch', () => {
    const onClick = vi.fn()
    const heard: EventTarget[] = []
    const listen = (e: Event) => heard.push(e.target!)
    document.addEventListener('click', listen, true)
    const { getByRole } = render(
      <button onClick={onClick}>
        Go
        <HapticSwitch />
      </button>,
    )
    fireEvent.click(find()!)
    document.removeEventListener('click', listen, true)
    expect(find()!.checked).toBe(true)
    expect(onClick).toHaveBeenCalledTimes(1)
    expect(heard).toEqual([getByRole('button')])
  })

  it('follows a link', async () => {
    render(
      <a href="#there">
        There
        <HapticSwitch />
      </a>,
    )
    fireEvent.click(find()!)
    await vi.waitFor(() => expect(window.location.hash).toBe('#there'))
  })

  it('is there only on an iPhone with sound on, or always for the sound button', () => {
    const { rerender } = render(<HapticSwitch />)
    act(() => prefs.set({ soundEnabled: false }))
    expect(find()).toBeNull()
    rerender(<HapticSwitch always />)
    expect(find()).not.toBeNull()
    cleanup()
    touch(false)
    render(<HapticSwitch always />)
    expect(find()).toBeNull()
  })
})
