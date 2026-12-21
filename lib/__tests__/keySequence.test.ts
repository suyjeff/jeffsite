import { describe, expect, it } from 'vitest'
import { createSequenceDetector, isPageTyping } from '../keySequence'

const run = (word: string, keys: string[]) => {
  const detect = createSequenceDetector(word)
  return keys.map((k) => detect(k))
}

describe('createSequenceDetector', () => {
  it('fires on the last key of the word, once', () => {
    expect(run('y2k', ['y', '2', 'k'])).toEqual([false, false, true])
  })
  it('is case-insensitive', () => {
    expect(run('y2k', ['Y', '2', 'K']).at(-1)).toBe(true)
  })
  it('starts over on a wrong key', () => {
    expect(run('y2k', ['y', '3', '2', 'k']).some(Boolean)).toBe(false)
  })
  it('lets a wrong key that is the first letter begin again', () => {
    expect(run('y2k', ['y', 'y', '2', 'k']).at(-1)).toBe(true)
    expect(run('y2k', ['y', '2', 'y', '2', 'k']).at(-1)).toBe(true)
  })
  it('ignores non-character keys', () => {
    expect(run('y2k', ['y', 'Shift', '2', 'ArrowLeft', 'k']).at(-1)).toBe(true)
  })
  it('fires again after a reset', () => {
    expect(run('y2k', ['y', '2', 'k', 'y', '2', 'k']).filter(Boolean)).toHaveLength(2)
  })
})

describe('isPageTyping', () => {
  const ev = (target: Element | null, mods: Partial<KeyboardEvent> = {}) =>
    ({ ctrlKey: false, metaKey: false, altKey: false, isComposing: false, target, ...mods }) as KeyboardEvent

  it('counts plain keys on the page', () => {
    expect(isPageTyping(ev(document.body))).toBe(true)
  })
  it('ignores fields', () => {
    const input = document.createElement('input')
    const area = document.createElement('div')
    area.setAttribute('contenteditable', '')
    const inner = document.createElement('span')
    area.append(inner)
    expect(isPageTyping(ev(input))).toBe(false)
    expect(isPageTyping(ev(inner))).toBe(false)
  })
  it('ignores modified keys', () => {
    expect(isPageTyping(ev(document.body, { metaKey: true }))).toBe(false)
    expect(isPageTyping(ev(document.body, { ctrlKey: true }))).toBe(false)
    expect(isPageTyping(ev(document.body, { altKey: true }))).toBe(false)
  })
})
