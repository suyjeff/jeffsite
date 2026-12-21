import { useSyncExternalStore } from 'react'

/**
 * Visitor preferences: one tiny external store, persisted to localStorage and mirrored onto <html> as
 * `data-theme` (the colour palette), `data-era` (the hash nav / toolbox skin) and `data-typeface` (the site's
 * font), so CSS does the theming.
 *
 *   const { era, palette, typeface, soundEnabled, toolboxUnlocked } = usePrefs()
 *   prefs.set({ era: 'aqua' })
 *
 * `palette: null` means the visitor hasn't picked one: the site is mauve. Light or dark comes only from the palette
 * (xbox-neon and rose-pine-moon are the dark ones); the OS colour scheme plays no part. pages/_document.tsx runs
 * `themeInitScript` before first paint so a static page never flashes the wrong palette.
 */

/** Left to right on the time machine's meter. */
export const ERAS = ['y2k', 'aqua', 'normal', 'liquid-glass'] as const
export type Era = (typeof ERAS)[number]

export const PALETTES = ['mauve', 'xbox-neon', 'pinkpantheress', 'rose-pine-moon'] as const
export type Palette = (typeof PALETTES)[number]

/** The typeface changer's choices. Each is paired with a palette for its orb's colour, but picking a palette never
 *  changes the font: the site stays Lars until the visitor picks another typeface. */
export const TYPEFACES = ['lars', 'geist-mono', 'blanco', 'monolisa'] as const
export type Typeface = (typeof TYPEFACES)[number]

export type Prefs = {
  era: Era
  /** null: not picked yet, so DEFAULT_PALETTE. */
  palette: Palette | null
  typeface: Typeface
  soundEnabled: boolean
  toolboxUnlocked: boolean
}

export const DEFAULT_PREFS: Prefs = { era: 'normal', palette: null, typeface: 'lars', soundEnabled: true, toolboxUnlocked: false }
export const STORAGE_KEY = 'jeffsite:prefs'
export const DEFAULT_PALETTE: Palette = 'mauve'

export const resolvePalette = (palette: Palette | null): Palette => palette ?? DEFAULT_PALETTE

/** The id of the site's theme-color meta in pages/_document.tsx. */
export const THEME_COLOR_ID = 'site-theme-color'

/**
 * Each palette's page background (--color-bg in styles/tokens.css, which a test keeps these in step with), for
 * the `theme-color` meta: the phone's status bar and browser chrome take the page's colour instead of white.
 */
export const PALETTE_BG: Record<Palette, string> = {
  mauve: '#fafafa',
  'xbox-neon': '#0d100d',
  pinkpantheress: '#ffe3ef',
  'rose-pine-moon': '#232136',
}

/** Read stored prefs defensively: anything missing, malformed or from an older shape falls back to its default. */
export function parsePrefs(raw: string | null | undefined): Prefs {
  let v: Record<string, unknown> = {}
  try {
    const parsed: unknown = raw ? JSON.parse(raw) : null
    if (parsed && typeof parsed === 'object') v = parsed as Record<string, unknown>
  } catch {
    // Not JSON: defaults.
  }
  return {
    era: (ERAS as readonly unknown[]).includes(v.era) ? (v.era as Era) : DEFAULT_PREFS.era,
    palette: (PALETTES as readonly unknown[]).includes(v.palette) ? (v.palette as Palette) : null,
    typeface: (TYPEFACES as readonly unknown[]).includes(v.typeface) ? (v.typeface as Typeface) : DEFAULT_PREFS.typeface,
    soundEnabled: typeof v.soundEnabled === 'boolean' ? v.soundEnabled : DEFAULT_PREFS.soundEnabled,
    toolboxUnlocked: typeof v.toolboxUnlocked === 'boolean' ? v.toolboxUnlocked : DEFAULT_PREFS.toolboxUnlocked,
  }
}

/**
 * Inline, render-blocking script for <head>: stamps data-theme, data-era and data-typeface on <html> before first
 * paint, and points the site's theme-color meta (#THEME_COLOR_ID, which must come before it) at the palette's
 * background. Only that one: a page with its own theme-color (the film room's) keeps it, since the first one in
 * <head> wins.
 * Built from the constants above so it can't drift from the store.
 */
export const themeInitScript = `(function(){var d=document.documentElement,p=null,e=null,t=null;try{var s=JSON.parse(localStorage.getItem(${JSON.stringify(
  STORAGE_KEY,
)})||'{}')||{};if(${JSON.stringify(PALETTES)}.indexOf(s.palette)>-1)p=s.palette;if(${JSON.stringify(
  ERAS,
)}.indexOf(s.era)>-1)e=s.era;if(${JSON.stringify(TYPEFACES)}.indexOf(s.typeface)>-1)t=s.typeface}catch(_){}p=p||${JSON.stringify(
  DEFAULT_PALETTE,
)};d.setAttribute('data-theme',p);d.setAttribute('data-era',e||${JSON.stringify(
  DEFAULT_PREFS.era,
)});d.setAttribute('data-typeface',t||${JSON.stringify(
  DEFAULT_PREFS.typeface,
)});var m=document.getElementById(${JSON.stringify(THEME_COLOR_ID)});if(m)m.setAttribute('content',${JSON.stringify(
  PALETTE_BG,
)}[p])})()`

// ---- The store.

let state: Prefs = DEFAULT_PREFS
let started = false
const listeners = new Set<() => void>()

function applyToDocument() {
  if (typeof document === 'undefined') return
  const root = document.documentElement
  const palette = resolvePalette(state.palette)
  root.setAttribute('data-theme', palette)
  root.setAttribute('data-era', state.era)
  root.setAttribute('data-typeface', state.typeface)
  document.getElementById(THEME_COLOR_ID)?.setAttribute('content', PALETTE_BG[palette])
}

function readStorage(): Prefs {
  try {
    return parsePrefs(window.localStorage.getItem(STORAGE_KEY))
  } catch {
    // Storage blocked (private mode, sandboxed frame): run from memory.
    return DEFAULT_PREFS
  }
}

const emit = () => listeners.forEach((fn) => fn())

/** First touch in the browser: load what was saved and start following other tabs. */
function start() {
  if (started || typeof window === 'undefined') return
  started = true
  state = readStorage()
  window.addEventListener('storage', (e) => {
    if (e.key !== null && e.key !== STORAGE_KEY) return
    state = readStorage()
    applyToDocument()
    emit()
  })
}

export const prefs = {
  get(): Prefs {
    start()
    return state
  },
  set(patch: Partial<Prefs>) {
    start()
    const next = { ...state, ...patch }
    if ((Object.keys(next) as (keyof Prefs)[]).every((k) => next[k] === state[k])) return
    state = next
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state))
    } catch {
      // Not persisted; still applies for this visit.
    }
    applyToDocument()
    emit()
  },
  subscribe(fn: () => void): () => void {
    start()
    listeners.add(fn)
    return () => {
      listeners.delete(fn)
    }
  },
}

const serverSnapshot = () => DEFAULT_PREFS

/** The prefs, live. Renders the defaults on the server and during hydration, then the visitor's own. */
export const usePrefs = (): Prefs => useSyncExternalStore(prefs.subscribe, prefs.get, serverSnapshot)

/** Test hook: forget everything, as if the module had just loaded. */
export function resetPrefsForTests() {
  state = DEFAULT_PREFS
  started = false
  listeners.clear()
}
