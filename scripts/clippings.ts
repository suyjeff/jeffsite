/**
 * Turns the files in clippings/<set>/ into what the clipping pages load. It runs before every
 * build (scripts/check.sh) and `npm run dev`, so adding a clipping only takes adding a file; clippings/README.md
 * says how. Nothing it writes is committed.
 *
 *   npm run clippings             build what's new or changed
 *   npm run clippings -- --force  rebuild everything
 *
 * A picture's description comes from its file name and its date from the commit that added it, unless
 * clippings/<set>/captions.md says otherwise (see lib/clippings/source.ts). Snippets and links are .md files that
 * carry their own details (lib/clippings/notes.ts) and go straight into the manifest, a link with its favicon from
 * clippings/favicons/ if there is one.
 *
 * For each picture the script writes, to public/media/clippings/<set>/:
 *   - still WebPs at the sizes the site shows it: the canvas tile at 1x and 2x, and the focus view at 2x
 *     (never wider than the original). They carry no metadata, so no camera or location data;
 *   - for an animation (gif, animated webp): an H.264 MP4 if ffmpeg is installed, which is a fraction of the
 *     size of a gif, otherwise an animated WebP at 1x and 2x tile size (sharp alone). The stills are its poster.
 * and to content/clippings/generated/<set>.json the manifest the site reads: each picture's size, dominant
 * colour and a tiny blurred placeholder, so the canvas reserves its space and never shifts while loading.
 * Filenames carry a hash of the original, so an unchanged picture is skipped (and a changed one never shows a
 * stale cached copy).
 */
import { createHash } from 'node:crypto'
import { spawnSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import sharp from 'sharp'
import { FOCUS_WIDTH, tileSize } from '../lib/clippings/layout'
import { isNote, parseNote, type Note } from '../lib/clippings/notes'
import { isPicture, listClippings, parseCaptions } from '../lib/clippings/source'
import type { CardClipping, Clipping, ClippingEntry, ClippingManifest, PictureClipping, Variant } from '../lib/clippings/types'
import { thoughts } from '../lib/site'

const ROOT = path.resolve(__dirname, '..')
const SRC = path.join(ROOT, 'clippings')
const FAVICONS = path.join(SRC, 'favicons')
const GENERATED = path.join(ROOT, 'content/clippings/generated')
// Not public/clippings/: a folder there would shadow the /clippings/<set> pages on GitHub Pages.
const PUBLIC = path.join(ROOT, 'public/media/clippings')

const force = process.argv.includes('--force')
const QUALITY = 76
const hasFfmpeg = spawnSync('ffmpeg', ['-version']).status === 0

const rel = (p: string) => path.relative(ROOT, p)
const size = (p: string) => (fs.existsSync(p) ? fs.statSync(p).size : 0)
const publicPath = (set: string, name: string) => path.join(PUBLIC, set, name)
const url = (set: string, name: string) => `/media/clippings/${set}/${name}`
const fileOf = (src: string) => path.join(ROOT, 'public', src)

function readJson<T>(file: string): T | null {
  return fs.existsSync(file) ? (JSON.parse(fs.readFileSync(file, 'utf8')) as T) : null
}

const git = (...args: string[]) => spawnSync('git', ['--literal-pathspecs', ...args], { cwd: ROOT, encoding: 'utf8' }).stdout?.trim() ?? ''

/** Shows up on the run's summary page in GitHub Actions, and as a plain line anywhere else. */
const warn = (message: string) => console.log(process.env.GITHUB_ACTIONS ? `::warning::${message}` : `  note: ${message}`)

/**
 * When the commit that added a file was made, following renames, or now for a file that isn't committed yet. Snippets
 * and links aren't followed: two from the same source are alike enough for git to take one for a copy of the other.
 */
function addedAt(file: string): string {
  const commits = git('log', ...(isNote(path.basename(file)) ? [] : ['--follow']), '--diff-filter=A', '--format=%aI', '--', rel(file))
  if (commits) return commits.split('\n').pop()!
  const now = new Date()
  return new Date(now.getTime() - now.getTimezoneOffset() * 60_000).toISOString()
}

/** The set's clippings in page order, from the files in its folder and its captions.md, and what each .md file holds. */
function entriesFor(set: string): { entries: ClippingEntry[]; notes: Map<string, Note> } {
  const dir = path.join(SRC, set)
  const files = fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => !f.startsWith('.') && f !== 'captions.md') : []
  const unsupported = files.filter((f) => !isPicture(f) && !isNote(f))
  if (unsupported.length) {
    throw new Error(`clippings/${set}/ can only hold JPG, PNG, WebP, GIF and AVIF pictures, and .md files for snippets and links. Convert or remove: ${unsupported.join(', ')}`)
  }
  const captionsFile = path.join(dir, 'captions.md')
  const captions = parseCaptions(fs.existsSync(captionsFile) ? fs.readFileSync(captionsFile, 'utf8') : '', `clippings/${set}/captions.md`)
  const notes = new Map(
    files.filter(isNote).map((f) => [f, parseNote(fs.readFileSync(path.join(dir, f), 'utf8'), `clippings/${set}/${f}`)]),
  )
  const known = [...[...notes].map(([name, { alt, caption }]) => ({ name, alt, caption })), ...captions]
  const { entries, unused } = listClippings(files, known, (f) => {
    const time = addedAt(path.join(dir, f))
    const day = notes.get(f)?.added
    // Keeping the time when the day agrees puts the newest of a day's clippings last.
    return !day || time.startsWith(day) ? time : day
  })
  for (const name of unused) warn(`clippings/${set}/captions.md has an entry for "${name}", but no picture has that name`)
  return { entries, notes }
}

/** A site's favicon, saved in clippings/favicons/ under its address, big enough for the focus view on a 2x screen. */
async function faviconFor(href: string): Promise<string | undefined> {
  const host = new URL(href).hostname.replace(/^www\./, '')
  const file = fs.existsSync(FAVICONS) ? fs.readdirSync(FAVICONS).find((f) => f.replace(/\.[a-z0-9]+$/i, '') === host) : undefined
  if (!file) return undefined
  const icon = await sharp(path.join(FAVICONS, file), { density: 300 })
    .resize(48, 48, { fit: 'contain', background: 'transparent' })
    .webp({ lossless: true })
    .toBuffer()
    .catch((err) => {
      throw new Error(`clippings/favicons/${file} can't be read as a picture: ${err instanceof Error ? err.message : err}`)
    })
  return `data:image/webp;base64,${icon.toString('base64')}`
}

/** A snippet or link: everything the page needs is in its file. */
async function card(entry: ClippingEntry, note: Note): Promise<CardClipping> {
  if (note.kind === 'text') return { ...entry, kind: 'text', paragraphs: note.paragraphs, source: note.source }
  const icon = await faviconFor(note.href)
  if (!icon) console.log(`  ${entry.id}: no favicon in clippings/favicons/, so it shows the pentagon`)
  return { ...entry, kind: 'link', href: note.href, name: note.name, note: note.note, icon }
}

const allFiles = (c: Clipping) => (c.kind !== 'picture' ? [] : [...c.stills, ...(c.animated ?? []), ...(c.video ? [c.video] : [])]).map((v) => fileOf(v.src))

async function build(set: string, entry: ClippingEntry, original: string, hash: string): Promise<PictureClipping> {
  const meta = await sharp(original, { animated: true }).metadata()
  // Phone photos are often stored sideways with a note on which way is up; autoOrient is the size once turned.
  const { width } = meta.autoOrient
  const height = meta.pageHeight ?? meta.autoOrient.height
  const frames = meta.pages ?? 1
  const tile = tileSize({ width, height })
  const widths = [...new Set([tile.w, tile.w * 2, FOCUS_WIDTH * 2].map((w) => Math.min(w, width)))].sort((a, b) => a - b)
  const base = `${entry.id}-${hash}`

  const stills: Variant[] = []
  for (const w of widths) {
    const name = `${base}-${w}.webp`
    await sharp(original).autoOrient().resize({ width: w }).webp({ quality: QUALITY, effort: 6 }).toFile(publicPath(set, name))
    stills.push({ w, src: url(set, name) })
  }

  const { dominant } = await sharp(original).stats()
  const color = '#' + [dominant.r, dominant.g, dominant.b].map((v) => v.toString(16).padStart(2, '0')).join('')
  const lqip = await sharp(original).autoOrient().resize({ width: 16 }).webp({ quality: 40 }).toBuffer()

  const out: PictureClipping = {
    ...entry,
    kind: 'picture',
    hash,
    width,
    height,
    color,
    lqip: `data:image/webp;base64,${lqip.toString('base64')}`,
    stills,
  }

  if (frames > 1) {
    // Even dimensions for H.264; 2x the tile, never past the original.
    const w = Math.min(width, tile.w * 2) & ~1
    if (hasFfmpeg) {
      const name = `${base}-${w}.mp4`
      const run = spawnSync('ffmpeg', [
        '-v', 'error', '-y', '-i', original,
        '-vf', `scale=${w}:-2:flags=lanczos,format=yuv420p`,
        '-c:v', 'libx264', '-crf', '26', '-preset', 'slow', '-movflags', '+faststart', '-an',
        publicPath(set, name),
      ])
      if (run.status !== 0) throw new Error(`ffmpeg failed on ${rel(original)}: ${run.stderr}`)
      out.video = { w, src: url(set, name) }
    } else {
      console.log(`  ${entry.id}: no ffmpeg, so animated WebP (bigger than MP4; install ffmpeg and run with --force to shrink)`)
      out.animated = []
      for (const aw of [...new Set([tile.w, w])]) {
        const name = `${base}-${aw}-anim.webp`
        await sharp(original, { animated: true }).resize({ width: aw }).webp({ quality: 60, effort: 4 }).toFile(publicPath(set, name))
        out.animated.push({ w: aw, src: url(set, name) })
      }
    }
  }
  return out
}

async function main() {
  fs.mkdirSync(GENERATED, { recursive: true })
  if (git('rev-parse', '--is-shallow-repository') === 'true') {
    warn('this clone has no full history, so some clippings may show the wrong date (git fetch --unshallow fixes it)')
  }
  const sets = thoughts.clippings.map((c) => c.set as string)
  for (const dir of fs.readdirSync(SRC, { withFileTypes: true })) {
    if (dir.isDirectory() && dir.name !== path.basename(FAVICONS) && !sets.includes(dir.name)) warn(`clippings/${dir.name}/ has no page on the site, so its clippings aren't shown`)
  }
  let before = 0
  let after = 0

  for (const set of sets) {
    const { entries: items, notes } = entriesFor(set)
    const manifestFile = path.join(GENERATED, `${set}.json`)
    const previous = new Map((readJson<ClippingManifest>(manifestFile)?.items ?? []).flatMap((c) => (c.kind === 'picture' ? [[c.id, c] as const] : [])))
    fs.mkdirSync(path.join(PUBLIC, set), { recursive: true })
    const built: Clipping[] = []
    console.log(`${set}: ${items.length} clipping${items.length === 1 ? '' : 's'}`)

    for (const entry of items) {
      const note = notes.get(entry.file)
      if (note) {
        built.push(await card(entry, note))
        console.log(`  ${entry.id}: ${note.kind}`)
        continue
      }
      const original = path.join(SRC, set, entry.file)
      const prev = previous.get(entry.id)
      const prevIntact = prev && allFiles(prev).every((f) => fs.existsSync(f))
      before += size(original)
      const hash = createHash('sha1').update(fs.readFileSync(original)).digest('hex').slice(0, 8)
      if (!force && prev?.hash === hash && prevIntact) {
        built.push({ ...prev, caption: undefined, ...entry })
        console.log(`  ${entry.id}: unchanged`)
        continue
      }
      built.push(
        await build(set, entry, original, hash).catch((err) => {
          throw new Error(`${rel(original)} can't be read as a picture: ${err instanceof Error ? err.message : err}`)
        }),
      )
      console.log(`  ${entry.id}: built`)
    }

    // Prune files no entry uses any more.
    const keep = new Set(built.flatMap(allFiles))
    for (const f of fs.readdirSync(path.join(PUBLIC, set))) {
      const p = publicPath(set, f)
      if (!keep.has(p)) fs.rmSync(p)
    }
    for (const c of built) {
      for (const f of allFiles(c)) after += size(f)
    }
    const manifest: ClippingManifest = { set, items: built }
    fs.writeFileSync(manifestFile, JSON.stringify(manifest, null, 2) + '\n')
  }

  const mb = (n: number) => `${(n / 1024 / 1024).toFixed(2)} MB`
  if (before) console.log(`\noriginals ${mb(before)} → web files ${mb(after)} (${Math.round((after / before) * 100)}%)`)
}

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err)
  process.exit(1)
})
