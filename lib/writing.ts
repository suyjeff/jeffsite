import fs from 'fs'
import path from 'path'
import matter from 'gray-matter'

/** Build-time access to the pieces in writing/*.md. Server only (getStaticProps / getStaticPaths). */

const dir = path.join(process.cwd(), 'writing')

export type PieceMeta = { slug: string; title: string; year: string }

export const pieceSlugs = () =>
  fs
    .readdirSync(dir)
    .filter((f) => f.endsWith('.md'))
    .map((f) => f.replace(/\.md$/, ''))

export function readPiece(slug: string): PieceMeta & { body: string } {
  const { data, content } = matter(fs.readFileSync(path.join(dir, `${slug}.md`), 'utf8'))
  return { slug, title: String(data.title), year: String(data.date).slice(0, 4), body: content }
}

/** Every piece, by title. */
export const listPieces = (): PieceMeta[] =>
  pieceSlugs()
    .map((slug) => {
      const { body: _body, ...meta } = readPiece(slug)
      return meta
    })
    .sort((a, b) => a.title.localeCompare(b.title))
