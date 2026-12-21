/**
 * Watches typed keys for a secret word. Pure: feed it keys, it says when the word has just been completed.
 *
 *   const detect = createSequenceDetector('y2k')
 *   detect('y'); detect('2'); detect('k') // → true
 *
 * Case-insensitive. A wrong key starts over, but still counts as the first letter if it is one ("yy2k" works).
 * Non-character keys (Shift, arrows…) are ignored rather than breaking the sequence.
 */
export function createSequenceDetector(word: string): (key: string) => boolean {
  const target = word.toLowerCase()
  let progress = 0
  return (key: string) => {
    if (key.length !== 1) return false
    const k = key.toLowerCase()
    if (k === target[progress]) progress++
    else progress = k === target[0] ? 1 : 0
    if (progress === target.length) {
      progress = 0
      return true
    }
    return false
  }
}

/** Keys typed into a field, or with a modifier held, are not the visitor typing at the page. */
export function isPageTyping(e: Pick<KeyboardEvent, 'ctrlKey' | 'metaKey' | 'altKey' | 'isComposing' | 'target'>): boolean {
  if (e.ctrlKey || e.metaKey || e.altKey || e.isComposing) return false
  const t = e.target as Element | null
  if (t && typeof t.closest === 'function' && t.closest('input, textarea, select, [contenteditable]:not([contenteditable="false"])'))
    return false
  return true
}
