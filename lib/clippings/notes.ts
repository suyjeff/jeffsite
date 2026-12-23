/**
 * Text snippets and links: the .md files in clippings/<set>/. Each has its details between two `---` lines, one
 * `name: value` per line, then the snippet (or, for a link, the line under it). clippings/README.md shows both.
 * Pure, so it's tested (see __tests__/notes.test.ts); scripts/clippings.ts does the reading.
 */
import { citedTitle } from './cite'
import { isDate } from './source'
import type { CardClipping, Source } from './types'

/** Parts of a bigger work, whose titles go in quotation marks. */
const PARTS = ['article', 'chapter', 'episode', 'essay', 'poem', 'post', 'song', 'story', 'talk', 'video']
/** Works that stand alone, whose titles go in italics. */
const WHOLES = ['album', 'book', 'film', 'play', 'podcast', 'report', 'show']
const TYPES = ['link', ...PARTS, ...WHOLES]
const FIELDS = ['type', 'title', 'author', 'publication', 'published', 'link', 'caption', 'added']

export type Note = { caption?: string; added?: string; alt: string } & (
  | Pick<Extract<CardClipping, { kind: 'text' }>, 'kind' | 'paragraphs' | 'source'>
  | Pick<Extract<CardClipping, { kind: 'link' }>, 'kind' | 'href' | 'name' | 'note'>
)

export const isNote = (file: string) => /\.md$/i.test(file) && file.toLowerCase() !== 'captions.md'

/** Straight quotes and apostrophes as typographic ones. */
export function curl(s: string): string {
  return s
    .replace(/(^|[\s([{—–‘“])"/g, '$1“')
    .replace(/"/g, '”')
    .replace(/'(?=\d\ds?\b)/g, '’')
    .replace(/(^|[\s([{—–“])'/g, '$1‘')
    .replace(/'/g, '’')
}

const isPublished = (s: string) =>
  /^\d{4}$/.test(s) || (/^\d{4}-\d{2}$/.test(s) && isDate(`${s}-01`)) || isDate(s)

export function parseNote(markdown: string, where: string): Note {
  const fail = (message: string): never => {
    throw new Error(`${where}: ${message}`)
  }
  const text = markdown.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n').trim()
  const [, head, body] =
    text.match(/^---[ \t]*\n([\s\S]*?)\n---[ \t]*(?:\n([\s\S]*))?$/) ??
    fail('start the file with its details between two "---" lines (clippings/README.md has examples)')

  const f: Record<string, string> = {}
  for (const line of head.split('\n')) {
    if (!line.trim()) continue
    const [, name, value] = line.match(/^\s*([a-z]+):\s*(.*?)\s*$/i) ?? fail(`can't read the line "${line.trim()}"`)
    const key = name.toLowerCase()
    if (!FIELDS.includes(key)) fail(`"${name}" isn't one of ${FIELDS.join(', ')}`)
    // One pair of quotes around a whole value is YAML's habit, not part of it.
    const bare = value.replace(/^(["'])((?:(?!\1).)*)\1$/, '$2')
    if (bare) f[key] = bare
  }

  const type = f.type?.toLowerCase()
  if (!TYPES.includes(type)) fail(`"type" must be one of ${TYPES.join(', ')}`)
  if (f.link && !/^https?:\/\/[^/\s]+\S*$/i.test(f.link)) fail('"link" must be a full address, starting with https://')
  if (f.added && !isDate(f.added)) fail('"added" must be a date like 2026-12-20')
  if (f.published && !isPublished(f.published)) fail('"published" must be a date like 2026-12-20, 2026-12 or 2026')

  const paragraphs = (body ?? '')
    .split(/\n[ \t]*\n/)
    .map((p) => curl(p.replace(/\s+/g, ' ').trim()))
    .filter(Boolean)
  const common = { ...(f.caption ? { caption: curl(f.caption) } : {}), ...(f.added ? { added: f.added } : {}) }

  if (type === 'link') {
    if (!f.link) fail('a link needs a "link"')
    const name = f.title ? curl(f.title) : new URL(f.link).hostname.replace(/^www\./, '')
    return { ...common, kind: 'link', alt: name, href: f.link, name, ...(paragraphs.length ? { note: paragraphs.join(' ') } : {}) }
  }

  if (!f.title) fail('a snippet needs a "title"')
  if (!paragraphs.length) fail('put the snippet under the second "---" line')
  // The card adds the quotation marks around the snippet, so a pair pasted with it goes.
  if (paragraphs.length === 1) paragraphs[0] = paragraphs[0].replace(/^“([^“”]*)”$/, '$1')
  const source: Source = {
    title: curl(f.title),
    whole: WHOLES.includes(type),
    ...(f.author ? { author: curl(f.author) } : {}),
    ...(f.publication ? { publication: curl(f.publication) } : {}),
    ...(f.published ? { published: f.published } : {}),
    ...(f.link ? { href: f.link } : {}),
  }
  return { ...common, kind: 'text', alt: `Snippet from ${citedTitle(source)}`, paragraphs, source }
}
