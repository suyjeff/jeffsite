import fs from 'fs'
import path from 'path'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import {
  DEFAULT_PREFS,
  PALETTE_BG,
  PALETTES,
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
  document.documentElement.removeAttribute('data-typeface')
  setSystemDark(false)
  resetPrefsForTests()
})

describe('parsePrefs', () => {
  it('falls back to defaults for missing, malformed or unknown values', () => {
    expect(parsePrefs(null)).toEqual(DEFAULT_PREFS)
    expect(parsePrefs('not json')).toEqual(DEFAULT_PREFS)
    expect(parsePrefs('[1]')).toEqual(DEFAULT_PREFS)
    expect(parsePrefs(JSON.stringify({ era: 'vista', palette: 'beige', typeface: 'comic-sans', soundEnabled: 'yes' }))).toEqual(DEFAULT_PREFS)
  })

  it('keeps valid values', () => {
    const saved = { era: 'aqua', palette: 'xbox-neon', typeface: 'blanco', soundEnabled: false, toolboxUnlocked: true }
    expect(parsePrefs(JSON.stringify(saved))).toEqual(saved)
  })
})

describe('resolvePalette', () => {
  it('is mauve until a palette is picked', () => {
    expect(resolvePalette(null)).toBe('mauve')
    expect(resolvePalette('pinkpantheress')).toBe('pinkpantheress')
    expect(resolvePalette('rose-pine-moon')).toBe('rose-pine-moon')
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

  it('keeps Lars when the palette changes, until a typeface is picked', () => {
    prefs.set({ palette: 'xbox-neon' })
    expect(prefs.get().typeface).toBe('lars')
    expect(document.documentElement.dataset.typeface).toBe('lars')
    prefs.set({ typeface: 'geist-mono' })
    expect(document.documentElement.dataset.typeface).toBe('geist-mono')
    expect(document.documentElement.dataset.theme).toBe('xbox-neon')
  })

  it('stays mauve when none is picked, whatever the system scheme', () => {
    setSystemDark(true)
    prefs.set({ era: 'aqua' })
    expect(document.documentElement.dataset.theme).toBe('mauve')
  })
})

describe('themeInitScript', () => {
  const run = () => new Function(themeInitScript)()

  it('stamps the saved palette, era and typeface', () => {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ era: 'y2k', palette: 'pinkpantheress', typeface: 'monolisa' }))
    run()
    expect(document.documentElement.dataset.typeface).toBe('monolisa')
    expect(document.documentElement.dataset.theme).toBe('pinkpantheress')
    expect(document.documentElement.dataset.era).toBe('y2k')
  })

  it('is mauve when nothing is saved, even on a dark system, and survives bad storage', () => {
    localStorage.setItem(STORAGE_KEY, '{{')
    setSystemDark(true)
    run()
    expect(document.documentElement.dataset.theme).toBe('mauve')
    expect(document.documentElement.dataset.era).toBe('normal')
    expect(document.documentElement.dataset.typeface).toBe('lars')
    expect(themeInitScript).not.toContain('prefers-color-scheme')
  })
})

describe('theme-color', () => {
  const meta = () => document.getElementById('site-theme-color')!

  beforeEach(() => {
    document.head.innerHTML = '<meta id="site-theme-color" name="theme-color" content="#fafafa">'
  })

  it("leaves a page's own theme-color alone", () => {
    document.head.insertAdjacentHTML('afterbegin', '<meta id="page" name="theme-color" content="#090A0C">')
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ palette: 'pinkpantheress' }))
    new Function(themeInitScript)()
    prefs.set({ palette: 'xbox-neon' })
    expect(document.getElementById('page')!.getAttribute('content')).toBe('#090A0C')
    expect(meta().getAttribute('content')).toBe('#0d100d')
  })

  it('follows the palette from the init script and from the store', () => {
    localStorage.setItem(STORAGE_KEY, JSON.stringify({ palette: 'rose-pine-moon' }))
    new Function(themeInitScript)()
    expect(meta().getAttribute('content')).toBe('#232136')
    prefs.set({ palette: 'xbox-neon' })
    expect(meta().getAttribute('content')).toBe('#0d100d')
  })

  it("matches each palette's --color-bg in styles/tokens.css", () => {
    const css = fs.readFileSync(path.join(process.cwd(), 'styles/tokens.css'), 'utf8')
    for (const palette of PALETTES) {
      const block = css.split(`[data-theme='${palette}']`)[1]
      expect(block, palette).toBeDefined()
      expect(block.match(/--color-bg:\s*([^;]+);/)![1].trim(), palette).toBe(PALETTE_BG[palette])
    }
  })
})
