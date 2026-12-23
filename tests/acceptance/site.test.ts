/**
 * Acceptance tests on the built site in out/, run by scripts/check.sh after `next build`. They pin what has to stay
 * true whatever a change does: every page builds, every internal link and asset lands on a built file, every piece of
 * writing is published and listed, and links people have already shared keep working.
 */
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs'
import path from 'node:path'
import matter from 'gray-matter'
import { describe, expect, it } from 'vitest'
import { clippingSets } from '../../lib/clippings'
import { resumeArt, resumePdf } from '../../components/resume/resumeText'

const root = path.resolve(__dirname, '../..')
const out = path.join(root, 'out')
const read = (file: string) => readFileSync(path.join(out, file), 'utf8')

function htmlFiles(dir = out): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) return entry.name === '_next' ? [] : htmlFiles(full)
    return entry.name.endsWith('.html') ? [path.relative(out, full)] : []
  })
}

/** Whether a root-relative URL is served by GitHub Pages from out/: the file itself, `<path>.html` or `<path>/index.html`. */
function served(url: string): boolean {
  const pathname = decodeURI(url.split(/[?#]/)[0])
  const file = path.join(out, pathname)
  return [file, `${file}.html`, path.join(file, 'index.html')].some((f) => existsSync(f) && statSync(f).isFile())
}

const escapeHtml = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#x27;')
const escapeRegExp = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')

const pieces = readdirSync(path.join(root, 'writing'))
  .filter((f) => f.endsWith('.md'))
  .map((f) => ({ slug: f.replace(/\.md$/, ''), ...(matter(readFileSync(path.join(root, 'writing', f), 'utf8')).data as { title: string; date: string }) }))

describe('the built site', () => {
  it('exists (run `next build` first)', () => {
    expect(existsSync(path.join(out, 'index.html'))).toBe(true)
  })

  it.each(['/', '/about', '/lab', '/writing', '/fantasy', '/404'])('has the page %s', (page) => {
    expect(served(page)).toBe(true)
  })

  it('serves every internal link and asset that a page points at', () => {
    const broken: string[] = []
    for (const file of htmlFiles()) {
      for (const [, url] of read(file).matchAll(/(?:href|src)="(\/(?!\/)[^"]*)"/g)) {
        if (!served(url.replace(/&amp;/g, '&'))) broken.push(`${file} -> ${url}`)
      }
    }
    expect(broken).toEqual([])
  })
})

describe('clippings', () => {
  it.each(Object.entries(clippingSets))('shows everything in clippings/%s', (set, items) => {
    // Git has no empty folders: with its last clipping gone, a set's folder is too.
    const dir = path.join(root, 'clippings', set)
    const files = (existsSync(dir) ? readdirSync(dir) : []).filter((f) => !f.startsWith('.') && f !== 'captions.md')
    expect(items.map((c) => c.file).sort()).toEqual(files.sort())
    const html = read(`clippings/${set}.html`)
    expect(items.filter((c) => !html.includes(`aria-label="${escapeHtml(c.alt)}"`)).map((c) => c.file)).toEqual([])
    // A snippet's or link's card goes to where it came from.
    const hrefs = items.flatMap((c) => (c.kind === 'text' ? (c.source.href ?? []) : c.kind === 'link' ? c.href : []))
    expect(hrefs.filter((href) => !html.includes(`href="${escapeHtml(href)}"`))).toEqual([])
  })
})

describe('writing', () => {
  it.each(pieces)('publishes $slug with its title and a valid date', ({ slug, title, date }) => {
    expect(title, `writing/${slug}.md needs a title in its frontmatter`).toBeTruthy()
    expect(date, `writing/${slug}.md needs a YYYY-MM-DD date in its frontmatter`).toMatch(/^\d{4}-\d{2}-\d{2}$/)
    expect(read(`writing/${slug}.html`)).toMatch(new RegExp(`<title[^>]*>${escapeRegExp(escapeHtml(title))}</title>`))
  })

  // The writing index is part of Thoughts now; /writing forwards there.
  it('lists every piece on /thoughts', () => {
    const index = read('thoughts.html')
    for (const { slug } of pieces) expect(index).toContain(`href="/writing/${slug}"`)
  })
})

describe('links people already shared', () => {
  it('forwards /fantasy to ff.sujeff.com with the query and hash', () => {
    expect(read('fantasy.html')).toContain('location.replace("https://ff.sujeff.com/" + location.search + location.hash)')
  })

  it('serves the résumé PDF and the art the viewer draws', () => {
    expect(served(resumePdf)).toBe(true)
    expect(served(resumeArt)).toBe(true)
  })
})
