import { beforeEach, describe, expect, it, vi } from 'vitest'
import {
  DEFAULT_PREFS,
  parsePrefs,
  prefs,
  resetPrefsForTests,
  resolvePalette,
  STORAGE_KEY,
  themeInitScript,
} from '../prefs'

const setSystemDark = (dark: boolean) => {
  window.matchMedia = vi.fn().mockReturnValue({ matches: dark, addEventListener: vi.fn() }) as never
}

beforeEach(() => {
  localStorage.clear()
  document.documentElement.removeAttribute('data-theme')
  document.documentElement.removeAttribute('data-era')
  setSystemDark(false)
  resetPrefsForTests()
})

describe('parsePrefs', () => {
  it('falls back to defaults for missing, malformed or unknown values', () => {
    expect(parsePrefs(null)).toEqual(DEFAULT_PREFS)
    expect(parsePrefs('not json')).toEqual(DEFAULT_PREFS)
    expect(parsePrefs('[1]')).toEqual(DEFAULT_PREFS)
    expect(parsePrefs(JSON.stringify({ era: 'vista', palette: 'beige', soundEnabled: 'yes' }))).toEqual(DEFAULT_PREFS)
  })

  it('keeps valid values', () => {
    const saved = { era: 'aqua', palette: 'xbox-neon', soundEnabled: false, toolboxUnlocked: true }
    expect(parsePrefs(JSON.stringify(saved))).toEqual(saved)
  })
})

describe('resolvePalette', () => {
  it('follows the system until a palette is picked', () => {
    expect(resolvePalette(null, false)).toBe('mauve')
    expect(resolvePalette(null, true)).toBe('rose-pine-moon')
    expect(resolvePalette('pinkpantheress', true)).toBe('pinkpantheress')
  })
})

describe('prefs store', () => {
  it('loads what was saved', () => {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ era: 'y2k', toolboxUnlocked: true }))
    expect(prefs.get()).toEqual({ ...DEFAULT_PREFS, era: 'y2k', toolboxUnlocked: true })
  })

  it('persists, stamps <html> and notifies on set', () => {
    const fn = vi.fn()
    prefs.subscribe(fn)
    prefs.set({ era: 'liquid-glass', palette: 'xbox-neon' })
    expect(fn).toHaveBeenCalledTimes(1)
    expect(parsePrefs(localStorage.getItem(STORAGE_KEY))).toMatchObject({ era: 'liquid-glass', palette: 'xbox-neon' })
    expect(document.documentElement.dataset.theme).toBe('xbox-neon')
    expect(document.documentElement.dataset.era).toBe('liquid-glass')
  })

  it('does nothing when nothing changed', () => {
    const fn = vi.fn()
    prefs.subscribe(fn)
    prefs.set({ era: 'normal' })
    expect(fn).not.toHaveBeenCalled()
  })

  it('uses the system palette when none is picked', () => {
    setSystemDark(true)
    prefs.set({ era: 'aqua' })
    expect(document.documentElement.dataset.theme).toBe('rose-pine-moon')
  })
})

describe('themeInitScript', () => {
  const run = () => new Function(themeInitScript)()

  it('stamps the saved palette and era', () => {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ era: 'y2k', palette: 'pinkpantheress' }))
    run()
    expect(document.documentElement.dataset.theme).toBe('pinkpantheress')
    expect(document.documentElement.dataset.era).toBe('y2k')
  })

  it('maps the system scheme when nothing is saved, and survives bad storage', () => {
    localStorage.setItem(STORAGE_KEY, '{{')
    setSystemDark(true)
    run()
    expect(document.documentElement.dataset.theme).toBe('rose-pine-moon')
    expect(document.documentElement.dataset.era).toBe('normal')
    setSystemDark(false)
    run()
    expect(document.documentElement.dataset.theme).toBe('mauve')
  })
})
