/**
 * Reads a clippings/<set>/ folder: what it holds, in what order, and what captions.md says about the pictures (the
 * snippets and links carry their own details, see notes.ts).
 * Pure, so it's tested (see __tests__/source.test.ts); scripts/clippings.ts does the reading and the resizing.
 */
import type { ClippingEntry } from './types'

export type Caption = { name: string; alt?: string; added?: string; caption?: string }

export const isPicture = (file: string) => /\.(jpe?g|png|webp|gif|avif)$/i.test(file)

const stem = (file: string) => file.replace(/\.[a-z0-9]+$/i, '')
/** Macs can store accents, and the space in a screenshot's name, as other characters than the ones you'd type. */
const tidy = (s: string) => s.normalize('NFC').replace(/\s+/g, ' ').trim()
const key = (s: string) => tidy(s).toLowerCase()

/** "Allen Iverson steps over Tyronn Lue.jpg" as a description; dashes and underscores stand for spaces if it has none. */
export function altFrom(file: string): string {
  const name = tidy(stem(file))
  return name.includes(' ') ? name : name.replace(/[-_]+/g, ' ').trim() || name
}

export function slug(file: string): string {
  const s = stem(file)
    .normalize('NFD')
    .replace(/[\u0300-\u036f'’]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .slice(0, 60)
    .replace(/^-+|-+$/g, '')
  return s || 'clipping'
}

/**
 * captions.md: a "## file name" heading per picture, then optional `alt:` and `added:` lines, then the caption.
 * Anything above the first heading is a note to whoever edits the file.
 */
export function parseCaptions(markdown: string, where = 'captions.md'): Caption[] {
  return markdown
    .replace(/^\uFEFF/, '')
    .replace(/\r\n?/g, '\n')
    .split(/^##[ \t]+/m)
    .slice(1)
    .map((section) => {
      const [heading, ...lines] = section.split('\n')
      const out: Caption = { name: tidy(heading) }
      while (lines.length) {
        const field = lines[0].match(/^\s*(alt|added):\s*(.*)$/i)
        if (!field && lines[0].trim()) break
        lines.shift()
        if (field?.[2].trim()) out[field[1].toLowerCase() as 'alt' | 'added'] = field[2].trim()
      }
      const caption = tidy(lines.join(' '))
      if (caption) out.caption = caption
      if (out.added && !isDate(out.added)) throw new Error(`${where}, "${out.name}": "added" must be a date like 2026-12-20`)
      return out
    })
}

export function isDate(s: string): boolean {
  const d = new Date(`${s}T00:00:00Z`)
  return /^\d{4}-\d{2}-\d{2}$/.test(s) && !Number.isNaN(d.getTime()) && d.toISOString().startsWith(s)
}

/**
 * The page's clippings, oldest first, so a new one goes at the end without moving the others. `captions` has what's
 * known about each file, and `addedAt` gives the ISO time a file was added, for the ones with no date there. Files
 * dated there on the same day keep the order they have there; ones added at the same moment go by name.
 */
export function listClippings(files: string[], captions: Caption[], addedAt: (file: string) => string) {
  const used = new Set<Caption>()
  const rows = files.map((file) => {
    const index = captions.findIndex((c) => key(c.name) === key(file))
    // The name without its extension will do, unless two pictures share it.
    const loose = files.filter((f) => key(stem(f)) === key(stem(file))).length === 1
    const at = index >= 0 || !loose ? index : captions.findIndex((c) => key(c.name) === key(stem(file)))
    const c = captions[at]
    if (c) used.add(c)
    const time = c?.added ?? addedAt(file)
    return { file, c, time, dated: Boolean(c?.added), at }
  })
  rows.sort((a, b) => {
    const day = a.time.slice(0, 10).localeCompare(b.time.slice(0, 10))
    if (day) return day
    if (a.dated !== b.dated) return a.dated ? -1 : 1
    if (a.dated) return a.at - b.at
    return Date.parse(a.time) - Date.parse(b.time) || a.file.localeCompare(b.file, 'en', { numeric: true })
  })

  const taken = new Set<string>()
  const entries = rows.map(({ file, c, time }): ClippingEntry => {
    let id = slug(file)
    for (let n = 2; taken.has(id); n++) id = `${slug(file)}-${n}`
    taken.add(id)
    return { id, file, alt: c?.alt ?? altFrom(file), ...(c?.caption ? { caption: c.caption } : {}), added: time.slice(0, 10) }
  })
  return { entries, unused: captions.filter((c) => !used.has(c)).map((c) => c.name) }
}
