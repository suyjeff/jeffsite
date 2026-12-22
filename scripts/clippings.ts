/**
 * Turns clipping originals into the small web pictures the clipping pages load.
 *
 *   npm run clippings             build what's new or changed
 *   npm run clippings -- --force  rebuild everything
 *
 * Adding a clipping:
 *   1. Drop the original (jpg, png, webp, gif…) into clippings-src/<set>/, e.g. clippings-src/basketball/.
 *      That folder is gitignored: originals stay on your machine, only the small copies are committed.
 *   2. Add an entry to content/clippings/<set>.json: id, file (the original's filename), alt (what the picture
 *      shows, for screen readers), caption (optional), added (YYYY-MM-DD). New entries go at the end, and
 *      each goes to the bottom of the shorter column without moving the others.
 *   3. Run `npm run clippings`.
 *   4. Commit content/clippings/ and public/media/clippings/.
 * To remove one, delete its entry and run the script: its files are pruned.
 *
 * For each picture the script writes, to public/media/clippings/<set>/:
 *   - still WebPs at the sizes the site shows it: the canvas tile at 1x and 2x, and the focus view at 2x
 *     (never wider than the original);
 *   - for an animation (gif, animated webp): an H.264 MP4 if ffmpeg is installed, which is a fraction of the
 *     size of a gif, otherwise an animated WebP at 1x and 2x tile size (sharp alone). The stills are its poster.
 * and to content/clippings/generated/<set>.json the manifest the site reads: each picture's size, dominant
 * colour and a tiny blurred placeholder, so the canvas reserves its space and never shifts while loading.
 * Filenames carry a hash of the original, so an unchanged picture is skipped (and a changed one never shows a
 * stale cached copy). An entry whose original isn't in the drop folder keeps its committed files, so the script
 * runs fine on a checkout without the originals.
 */
import { createHash } from 'node:crypto'
import { spawnSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import sharp from 'sharp'
import { FOCUS_WIDTH, tileSize } from '../lib/clippings/layout'
import type { Clipping, ClippingEntry, ClippingManifest, Variant } from '../lib/clippings/types'

const ROOT = path.resolve(__dirname, '..')
const CONTENT = path.join(ROOT, 'content/clippings')
const GENERATED = path.join(CONTENT, 'generated')
const SRC = path.join(ROOT, 'clippings-src')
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

function check(set: string, items: ClippingEntry[]) {
  const ids = new Set<string>()
  for (const item of items) {
    const where = `content/clippings/${set}.json, "${item.id ?? '?'}"`
    if (!item.id || !/^[a-z0-9-]+$/.test(item.id)) throw new Error(`${where}: id must be lowercase letters, digits and dashes`)
    if (ids.has(item.id)) throw new Error(`${where}: id used twice`)
    ids.add(item.id)
    if (!item.file) throw new Error(`${where}: missing "file"`)
    if (!item.alt?.trim()) throw new Error(`${where}: missing "alt" (describe the picture for screen readers)`)
    if (!/^\d{4}-\d{2}-\d{2}$/.test(item.added ?? '')) throw new Error(`${where}: "added" must be YYYY-MM-DD`)
  }
}

const allFiles = (c: Clipping) => [...c.stills, ...(c.animated ?? []), ...(c.video ? [c.video] : [])].map((v) => fileOf(v.src))

async function build(set: string, entry: ClippingEntry, original: string, hash: string): Promise<Clipping> {
  const meta = await sharp(original, { animated: true }).metadata()
  const width = meta.width!
  const height = meta.pageHeight ?? meta.height!
  const frames = meta.pages ?? 1
  const tile = tileSize({ width, height })
  const widths = [...new Set([tile.w, tile.w * 2, FOCUS_WIDTH * 2].map((w) => Math.min(w, width)))].sort((a, b) => a - b)
  const base = `${entry.id}-${hash}`

  const stills: Variant[] = []
  for (const w of widths) {
    const name = `${base}-${w}.webp`
    await sharp(original).resize({ width: w }).webp({ quality: QUALITY, effort: 6 }).toFile(publicPath(set, name))
    stills.push({ w, src: url(set, name) })
  }

  const { dominant } = await sharp(original).stats()
  const color = '#' + [dominant.r, dominant.g, dominant.b].map((v) => v.toString(16).padStart(2, '0')).join('')
  const lqip = await sharp(original).resize({ width: 16 }).webp({ quality: 40 }).toBuffer()

  const out: Clipping = {
    ...entry,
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
  const sets = fs
    .readdirSync(CONTENT)
    .filter((f) => f.endsWith('.json'))
    .map((f) => f.replace(/\.json$/, ''))
  let before = 0
  let after = 0

  for (const set of sets) {
    const { items } = readJson<{ items: ClippingEntry[] }>(path.join(CONTENT, `${set}.json`))!
    check(set, items)
    const manifestFile = path.join(GENERATED, `${set}.json`)
    const previous = new Map((readJson<ClippingManifest>(manifestFile)?.items ?? []).map((c) => [c.id, c]))
    fs.mkdirSync(path.join(PUBLIC, set), { recursive: true })
    const built: Clipping[] = []
    console.log(`${set}: ${items.length} clipping${items.length === 1 ? '' : 's'}`)

    for (const entry of items) {
      const original = path.join(SRC, set, entry.file)
      const prev = previous.get(entry.id)
      const prevIntact = prev && allFiles(prev).every((f) => fs.existsSync(f))
      if (!fs.existsSync(original)) {
        if (!prev || !prevIntact) throw new Error(`${rel(original)} is missing, and "${entry.id}" has no built files to keep`)
        built.push({ ...prev, ...entry })
        continue
      }
      before += size(original)
      const hash = createHash('sha1').update(fs.readFileSync(original)).digest('hex').slice(0, 8)
      if (!force && prev?.hash === hash && prevIntact) {
        built.push({ ...prev, ...entry })
        console.log(`  ${entry.id}: unchanged`)
        continue
      }
      built.push(await build(set, entry, original, hash))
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
