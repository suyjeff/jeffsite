import { useSyncExternalStore } from 'react'

/**
 * Visitor preferences: one tiny external store, persisted to localStorage and mirrored onto <html> as
 * `data-theme` (the colour palette) and `data-era` (the hash nav / toolbox skin), so CSS does the theming.
 *
 *   const { era, palette, soundEnabled, toolboxUnlocked } = usePrefs()
 *   prefs.set({ era: 'aqua' })
 *
 * `palette: null` means the visitor hasn't picked one, and the palette follows the system: rose-pine-moon when
 * the OS is dark, mauve otherwise. pages/_document.tsx runs `themeInitScript` before first paint so a static
 * page never flashes the wrong palette.
 */

/** Left to right on the time machine's meter. */
export const ERAS = ['y2k', 'aqua', 'normal', 'liquid-glass'] as const
export type Era = (typeof ERAS)[number]

export const PALETTES = ['mauve', 'xbox-neon', 'pinkpantheress', 'rose-pine-moon'] as const
export type Palette = (typeof PALETTES)[number]

export type Prefs = {
  era: Era
  /** null: follow the system (see resolvePalette). */
  palette: Palette | null
  soundEnabled: boolean
  toolboxUnlocked: boolean
}

export const DEFAULT_PREFS: Prefs = { era: 'normal', palette: null, soundEnabled: true, toolboxUnlocked: false }
export const STORAGE_KEY = 'jeffsite:prefs'
export const SYSTEM_LIGHT: Palette = 'mauve'
export const SYSTEM_DARK: Palette = 'rose-pine-moon'

export const resolvePalette = (palette: Palette | null, systemDark: boolean): Palette =>
  palette ?? (systemDark ? SYSTEM_DARK : SYSTEM_LIGHT)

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
    soundEnabled: typeof v.soundEnabled === 'boolean' ? v.soundEnabled : DEFAULT_PREFS.soundEnabled,
    toolboxUnlocked: typeof v.toolboxUnlocked === 'boolean' ? v.toolboxUnlocked : DEFAULT_PREFS.toolboxUnlocked,
  }
}

/**
 * Inline, render-blocking script for <head>: stamps data-theme and data-era on <html> before first paint.
 * Built from the constants above so it can't drift from the store.
 */
export const themeInitScript = `(function(){var d=document.documentElement,p=null,e=null;try{var s=JSON.parse(localStorage.getItem(${JSON.stringify(
  STORAGE_KEY,
)})||'{}')||{};if(${JSON.stringify(PALETTES)}.indexOf(s.palette)>-1)p=s.palette;if(${JSON.stringify(
  ERAS,
)}.indexOf(s.era)>-1)e=s.era}catch(_){}if(!p){var m=false;try{m=matchMedia('(prefers-color-scheme: dark)').matches}catch(_){}p=m?${JSON.stringify(
  SYSTEM_DARK,
)}:${JSON.stringify(SYSTEM_LIGHT)}}d.setAttribute('data-theme',p);d.setAttribute('data-era',e||${JSON.stringify(
  DEFAULT_PREFS.era,
)})})()`

// ---- The store.

let state: Prefs = DEFAULT_PREFS
let started = false
const listeners = new Set<() => void>()

const systemDark = () =>
  typeof window !== 'undefined' && !!window.matchMedia?.('(prefers-color-scheme: dark)').matches

function applyToDocument() {
  if (typeof document === 'undefined') return
  const root = document.documentElement
  root.setAttribute('data-theme', resolvePalette(state.palette, systemDark()))
  root.setAttribute('data-era', state.era)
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

/** First touch in the browser: load what was saved and start following other tabs and the system scheme. */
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
  window.matchMedia?.('(prefers-color-scheme: dark)').addEventListener?.('change', applyToDocument)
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
