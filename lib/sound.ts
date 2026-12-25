import type { PlayOptions, SoundName, ThemeName } from 'cuelume'
import { vibrateFor } from './haptics'
import { prefs, type Era } from './prefs'

/**
 * Interaction sound, on top of cuelume.
 *
 *   sound.play('attention')                    // from code
 *   <button data-sound="toggle">               // or tag the element and let the page listener play it
 *
 * Tagging (handled by one delegated listener, see `bindSound`):
 *   data-sound="<cue>"          click plays that cue. "none" keeps the element and everything in it silent.
 *   data-sound-volume="0.6"     0–1, for that element's click cue
 *   data-sound-emphasis         "subtle" | "normal" | "strong"
 *   data-sound-direction        "forward" | "back" (toggle off, navigate back)
 *   data-sound-hover="<cue>"    mouse entering plays that cue, quick and quiet (leaving plays nothing)
 *
 * Untagged clicks: a link that stays in the portfolio plays `open`, a link that leaves it
 * plays `select`, a click on the page itself plays `tap`, and untagged controls stay quiet. The innermost
 * tagged element, link or control decides.
 *
 * Everything honours the visitor's sound preference, and the material follows the era. On a touch screen each cue
 * comes with a light haptic (lib/haptics.ts); on an iPhone a control needs a HapticSwitch inside it for that.
 */

export type Cue = SoundName

type SoundOptions = PlayOptions & {
  /** Play even when sound is off: for the click that turns sound off, so it still answers. */
  force?: boolean
}

/** A quiet personal site: cuelume's output stage is boosted, so half is plenty. */
export const GLOBAL_VOLUME = 0.5
/** Hover cues play well under the click cues: they sound every time a row is crossed. */
export const HOVER_VOLUME = 0.3
/** cuelume's shortest `count`: "quicker". */
export const HOVER_COUNT_MS = 300

const ERA_THEME: Record<Era, ThemeName> = {
  normal: 'default',
  y2k: 'mech',
  aqua: 'bubble',
  'liquid-glass': 'press',
}

type Cuelume = typeof import('cuelume')
let lib: Cuelume | null = null
let loading: Promise<void> | null = null

export const sound = {
  /** Load cuelume (kept out of the first bundle) and set the site's volume. Safe to repeat. */
  init(): Promise<void> {
    if (!loading) {
      loading = import('cuelume')
        .then((m) => {
          lib = m
          m.setVolume(GLOBAL_VOLUME)
        })
        .catch(() => {
          // No sound is fine; let a later init try again.
          loading = null
        })
    }
    return loading
  },

  play(cue: Cue, { force, ...options }: SoundOptions = {}) {
    if (!lib) {
      void sound.init()
      return
    }
    const { soundEnabled, era } = prefs.get()
    if (!force && !soundEnabled) return
    // The material is read at each play, so it can never be out of step with the era.
    lib.play(cue, { theme: ERA_THEME[era], ...options })
    vibrateFor(cue, { subtle: options.emphasis === 'subtle' })
  },
}

// ---- The page listener.

const CONTROLS = 'button, input, select, textarea, label, summary, [role="button"], [contenteditable]'
const DECIDERS = `[data-sound], a[href], ${CONTROLS}`

const num = (v: string | undefined) => {
  const n = v === undefined ? NaN : Number(v)
  return Number.isFinite(n) ? n : undefined
}

/** What a click on `target` should sound like, or null for silence. Pure, so the mapping is testable. */
export function cueForClick(target: Element): { cue: Cue; options: PlayOptions } | null {
  const el = target.closest<HTMLElement>(DECIDERS)
  if (!el) return { cue: 'tap', options: {} }
  const tagged = el.dataset.sound
  if (tagged !== undefined) {
    if (!tagged || tagged === 'none') return null
    return {
      cue: tagged as Cue,
      options: {
        volume: num(el.dataset.soundVolume),
        emphasis: el.dataset.soundEmphasis as PlayOptions['emphasis'],
        direction: el.dataset.soundDirection as PlayOptions['direction'],
      },
    }
  }
  if (el.matches('a[href]')) {
    const internal = (el as HTMLAnchorElement).origin === window.location.origin
    return { cue: internal ? 'open' : 'select', options: {} }
  }
  return null
}

/**
 * One listener for the whole page. Returns its undo. Capturing, so a component that stops a click from
 * bubbling still sounds.
 */
export function bindSound(root: Document = document): () => void {
  void sound.init()

  const onClick = (e: MouseEvent) => {
    if (!(e.target instanceof Element)) return
    const hit = cueForClick(e.target)
    if (!hit) return
    // Dragging out a text selection ends in a click too; that isn't a tap on the page.
    if (hit.cue === 'tap' && !window.getSelection()?.isCollapsed) return
    sound.play(hit.cue, hit.options)
  }

  const onOver = (e: PointerEvent) => {
    if (e.pointerType !== 'mouse' || !(e.target instanceof Element)) return
    const el = e.target.closest<HTMLElement>('[data-sound-hover]')
    // Moving between an element's own children isn't entering it again.
    if (!el || (e.relatedTarget instanceof Node && el.contains(e.relatedTarget))) return
    const cue = el.dataset.soundHover
    if (!cue) return
    sound.play(cue as Cue, { volume: HOVER_VOLUME, duration: HOVER_COUNT_MS })
  }

  root.addEventListener('click', onClick, true)
  root.addEventListener('pointerover', onOver, true)
  return () => {
    root.removeEventListener('click', onClick, true)
    root.removeEventListener('pointerover', onOver, true)
  }
}
