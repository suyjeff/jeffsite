/** How a snippet's source is written out, after the Chicago Manual: titles of parts in quotation marks, dates in full. */
import type { Source } from './types'

/** Text about to go inside quotation marks: the ones already in it become single. */
export const nested = (s: string) => s.replace(/“/g, '‘').replace(/”/g, '’')

/** "November 20, 2026" from "2026-11-20", "November 2026" from "2026-11", and a year as it is. */
export function formatPublished(published: string): string {
  const [y, m, d] = published.split('-').map(Number)
  if (!m) return published
  const month = new Date(y, m - 1, 1).toLocaleDateString('en-US', { month: 'long' })
  return d ? `${month} ${d}, ${y}` : `${month} ${y}`
}

/** The title as it's printed: in quotation marks, or bare when it's set in italics. */
export const citedTitle = (s: Source) => (s.whole ? s.title : `“${nested(s.title)}”`)
