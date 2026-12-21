import { beforeEach, describe, expect, it, vi } from 'vitest'

const cuelume = vi.hoisted(() => ({ play: vi.fn(), setVolume: vi.fn() }))
vi.mock('cuelume', () => cuelume)

import { prefs, resetPrefsForTests } from '../prefs'
import { bindSound, cueForClick, GLOBAL_VOLUME, HOVER_COUNT_MS, HOVER_VOLUME, sound } from '../sound'

const ORIGIN = 'https://sujeff.com/thoughts'

const el = (html: string, selector: string) => {
  document.body.innerHTML = html
  return document.querySelector(selector)!
}

describe('cueForClick', () => {
  it('taps on the page itself', () => {
    expect(cueForClick(el('<main><p>text</p></main>', 'p'), ORIGIN)).toEqual({ cue: 'tap', options: {} })
  })

  it('opens for links that stay in the portfolio and selects for ones that leave', () => {
    expect(cueForClick(el('<a href="/about"><span>About</span></a>', 'span'), ORIGIN)?.cue).toBe('open')
    expect(cueForClick(el('<a href="https://x.com/suuujeff">X</a>', 'a'), ORIGIN)?.cue).toBe('select')
    expect(cueForClick(el('<a href="mailto:a@b.c">Email</a>', 'a'), ORIGIN)?.cue).toBe('select')
  })

  it('lets a tag decide, with its options', () => {
    expect(cueForClick(el('<a href="/about" data-sound="navigate">About</a>', 'a'), ORIGIN)?.cue).toBe('navigate')
    expect(
      cueForClick(
        el('<button data-sound="toggle" data-sound-direction="back" data-sound-volume="0.4"><svg></svg></button>', 'svg'),
        ORIGIN,
      ),
    ).toEqual({ cue: 'toggle', options: { volume: 0.4, emphasis: undefined, direction: 'back' } })
  })

  it('is silent for "none", for everything inside it, and for untagged controls', () => {
    expect(cueForClick(el('<div data-sound="none"><p>x</p></div>', 'p'), ORIGIN)).toBeNull()
    expect(cueForClick(el('<button>x</button>', 'button'), ORIGIN)).toBeNull()
  })

  it('goes by the innermost decider', () => {
    expect(cueForClick(el('<div data-sound="none"><a href="/about">x</a></div>', 'a'), ORIGIN)?.cue).toBe('open')
  })
})

describe('sound', () => {
  beforeEach(async () => {
    localStorage.clear()
    resetPrefsForTests()
    await sound.init()
    cuelume.play.mockClear()
  })

  it('sets a quiet global volume', () => {
    expect(cuelume.setVolume).toHaveBeenCalledWith(GLOBAL_VOLUME)
  })

  it('plays, unless sound is off', () => {
    sound.play('open')
    expect(cuelume.play).toHaveBeenCalledWith('open', { theme: 'default' })
    prefs.set({ soundEnabled: false })
    sound.play('open')
    expect(cuelume.play).toHaveBeenCalledTimes(1)
    sound.play('toggle', { force: true, direction: 'back' })
    expect(cuelume.play).toHaveBeenLastCalledWith('toggle', { theme: 'default', direction: 'back' })
  })

  it('follows the era', () => {
    const themeFor = (era: Parameters<typeof prefs.set>[0]['era']) => {
      prefs.set({ era })
      sound.play('tap')
      return cuelume.play.mock.lastCall?.[1].theme
    }
    expect(themeFor('y2k')).toBe('mech')
    expect(themeFor('aqua')).toBe('bubble')
    expect(themeFor('liquid-glass')).toBe('press')
    expect(themeFor('normal')).toBe('default')
  })

  it('plays clicks and hovers from one listener', () => {
    const unbind = bindSound()
    const link = el('<a href="/clippings/basketball" data-sound-hover="count"><span>Basketball</span></a>', 'a')
    link.addEventListener('click', (e) => e.preventDefault())
    link.querySelector('span')!.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }))
    expect(cuelume.play).toHaveBeenLastCalledWith('open', { theme: 'default' })

    const over = (target: Element, relatedTarget: Element | null) => {
      const e = new MouseEvent('pointerover', { bubbles: true, relatedTarget })
      Object.defineProperty(e, 'pointerType', { value: 'mouse' })
      target.dispatchEvent(e)
    }
    over(link, document.body)
    expect(cuelume.play).toHaveBeenLastCalledWith('count', { theme: 'default', volume: HOVER_VOLUME, duration: HOVER_COUNT_MS })
    // Moving within the link is not a new hover.
    over(link.querySelector('span')!, link)
    expect(cuelume.play).toHaveBeenCalledTimes(2)

    unbind()
    link.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }))
    expect(cuelume.play).toHaveBeenCalledTimes(2)
  })
})
