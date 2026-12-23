import { describe, expect, it } from 'vitest'
import { altFrom, isPicture, listClippings, parseCaptions, slug } from '../source'

const never = () => {
  throw new Error('should not be asked')
}

describe('file names', () => {
  it('reads a description from the name', () => {
    expect(altFrom('Allen Iverson steps over Tyronn Lue.jpg')).toBe('Allen Iverson steps over Tyronn Lue')
    expect(altFrom('dubs_running.jpg')).toBe('dubs running')
    expect(altFrom('Michael Kidd-Gilchrist dunks.PNG')).toBe('Michael Kidd-Gilchrist dunks')
  })

  it('makes a slug that is safe in a URL', () => {
    expect(slug('tyson_beckford.jpeg')).toBe('tyson-beckford')
    expect(slug('Dončić’s “stepback” #77?.png')).toBe('doncics-stepback-77')
    expect(slug('東京.png')).toBe('clipping')
  })

  it('knows which files are pictures', () => {
    expect(['a.JPG', 'a.jpeg', 'a.gif', 'a.webp'].every(isPicture)).toBe(true)
    expect(['a.heic', 'a.mp4', 'notes.txt', 'jpg'].some(isPicture)).toBe(false)
  })
})

describe('parseCaptions', () => {
  it('reads the fields and the caption, and skips the note at the top', () => {
    const md = '# Basketball\r\n\r\nHow this works.\r\n\r\n## a.jpg\r\n\r\nalt: A dunk: the big one\r\nadded: 2026-12-20\r\n\r\nLine one\r\nline two.\r\n\r\n## b.jpg\r\nJust a caption'
    expect(parseCaptions(md)).toEqual([
      { name: 'a.jpg', alt: 'A dunk: the big one', added: '2026-12-20', caption: 'Line one line two.' },
      { name: 'b.jpg', caption: 'Just a caption' },
    ])
    expect(parseCaptions('')).toEqual([])
  })

  it('rejects a date it cannot read', () => {
    expect(() => parseCaptions('## a.jpg\nadded: Dec 20')).toThrow(/a\.jpg.*2026-12-20/)
    expect(() => parseCaptions('## a.jpg\nadded: 2026-02-31')).toThrow()
  })
})

describe('listClippings', () => {
  it('puts new pictures after the ones already there', () => {
    const captions = parseCaptions('## z.jpg\nadded: 2026-12-20\n## a.jpg\nadded: 2026-12-20')
    const times: Record<string, string> = { 'new 2.png': '2026-12-24T09:00:00-05:00', 'new 10.png': '2026-12-24T09:00:00-05:00', 'mid.png': '2026-12-24T13:30:00Z' }
    const { entries } = listClippings(['a.jpg', 'new 10.png', 'new 2.png', 'mid.png', 'z.jpg'], captions, (f) => times[f])
    expect(entries.map((e) => e.file)).toEqual(['z.jpg', 'a.jpg', 'mid.png', 'new 2.png', 'new 10.png'])
    expect(entries[4]).toEqual({ id: 'new-10', file: 'new 10.png', alt: 'new 10', added: '2026-12-24' })
  })

  it('matches captions loosely, and reports the ones without a picture', () => {
    const captions = parseCaptions('## The Answer\nadded: 2026-12-20\n\nHi\n## gone.jpg\nBye')
    const { entries, unused } = listClippings(['the answer.JPG'], captions, never)
    expect(entries[0].caption).toBe('Hi')
    expect(unused).toEqual(['gone.jpg'])
  })

  it('gives pictures with the same name different ids', () => {
    const { entries } = listClippings(['a.jpg', 'a.png'], [], () => '2026-12-24T00:00:00Z')
    expect(entries.map((e) => e.id)).toEqual(['a', 'a-2'])
  })
})
