/**
 * Pressing on empty parts of the page shouldn't start a text selection (the browser otherwise grabs the nearest
 * text and selects from there on a drag or double-click). The press still clicks, so it still sounds its tap.
 *
 * "Empty" is any element with no text of its own and nothing to interact with: the page, the column, a list or
 * section around rows. A press on a line of text, a control, or anything editable behaves as usual.
 */
const INTERACTIVE = 'a, button, input, textarea, select, label, summary, [contenteditable], [tabindex], img, svg, video, canvas'

export function isEmptyTarget(el: Element): boolean {
  if (el.closest(INTERACTIVE)) return false
  for (const node of Array.from(el.childNodes)) {
    if (node.nodeType === Node.TEXT_NODE && node.textContent?.trim()) return false
  }
  return true
}

/** One listener for the whole page. Returns its undo. */
export function bindEmptyPress(root: Document = document): () => void {
  const onDown = (e: MouseEvent) => {
    if (e.button !== 0 || !(e.target instanceof Element)) return
    if (!isEmptyTarget(e.target)) return
    e.preventDefault()
    // Pressing empty space still lets go of whatever had focus or was selected, as it would have.
    const active = document.activeElement
    if (active instanceof HTMLElement && active !== document.body) active.blur()
    window.getSelection()?.removeAllRanges()
  }
  root.addEventListener('mousedown', onDown)
  return () => root.removeEventListener('mousedown', onDown)
}
