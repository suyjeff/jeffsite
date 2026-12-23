import { describe, expect, it } from 'vitest'
import { citedTitle, formatPublished } from '../cite'
import { curl, isNote, parseNote } from '../notes'

const note = (head: string, body = '') => parseNote(`---\n${head}\n---\n\n${body}\n`, 'x.md')

describe('parseNote', () => {
  it('reads a snippet and its source', () => {
    const n = note(
      'type: article\ntitle: Taste: A "Short" History\nauthor: A. Writer\npublication: The Paper\npublished: 2026-11-20\nlink: https://example.com/a?b=1&c=2\nadded: 2026-12-23\ncaption: It\'s good',
      '"It\'s one line\nwrapped."\n',
    )
    expect(n).toEqual({
      kind: 'text',
      alt: 'Snippet from “Taste: A ‘Short’ History”',
      added: '2026-12-23',
      caption: 'It’s good',
      paragraphs: ['It’s one line wrapped.'],
      source: {
        title: 'Taste: A “Short” History',
        whole: false,
        author: 'A. Writer',
        publication: 'The Paper',
        published: '2026-11-20',
        href: 'https://example.com/a?b=1&c=2',
      },
    })
  })

  it('keeps paragraphs apart, and quotation marks that are part of the snippet', () => {
    const n = note('type: book\ntitle: "A Book"', '"Yes," she said, "no."\r\n\r\nSecond.')
    expect(n).toMatchObject({ paragraphs: ['“Yes,” she said, “no.”', 'Second.'], source: { title: 'A Book', whole: true } })
  })

  it('only drops quotation marks that are a pair around the whole value', () => {
    expect(note('type: article\ntitle: "Heroes" and "Villains"', 'B')).toMatchObject({ source: { title: '“Heroes” and “Villains”' } })
  })

  it('names a link after its site unless it has a title', () => {
    expect(note('type: link\nlink: https://www.example.com/x', 'Made by someone')).toEqual({
      kind: 'link', alt: 'example.com', name: 'example.com', href: 'https://www.example.com/x', note: 'Made by someone',
    })
    expect(note('type: link\nlink: https://example.com\ntitle: Example')).toMatchObject({ name: 'Example' })
  })

  it.each([
    ['no details', () => parseNote('Just text', 'x.md'), /x\.md.*---/],
    ['an unknown type', () => note('type: tweet\ntitle: A', 'B'), /"type" must be one of/],
    ['a misspelt field', () => note('type: book\ntilte: A', 'B'), /"tilte"/],
    ['no title', () => note('type: book', 'B'), /needs a "title"/],
    ['no snippet', () => note('type: book\ntitle: A'), /put the snippet/],
    ['a link that is not a web address', () => note('type: link\nlink: javascript:alert(1)'), /full address/],
    ['a link with no address', () => note('type: link'), /needs a "link"/],
    ['an impossible date', () => note('type: book\ntitle: A\npublished: 2026-02-31', 'B'), /"published"/],
  ])('explains %s', (_, run, message) => {
    expect(run).toThrow(message)
  })

  it('leaves captions.md to the pictures', () => {
    expect([isNote('a.md'), isNote('captions.md'), isNote('a.jpg')]).toEqual([true, false, false])
  })
})

describe('typography', () => {
  it('curls quotation marks and apostrophes', () => {
    expect(curl(`"Don't," he said ('really'), "in the '90s"`)).toBe('“Don’t,” he said (‘really’), “in the ’90s”')
    expect(curl("the '96 Bulls and '03 draft")).toBe('the ’96 Bulls and ’03 draft')
  })

  it('writes dates out as far as they are known', () => {
    expect(['2026-11-20', '2026-11', '2026'].map(formatPublished)).toEqual(['November 20, 2026', 'November 2026', '2026'])
  })

  it('quotes the title of a part and not of a whole work', () => {
    expect(citedTitle({ title: 'A', whole: false })).toBe('“A”')
    expect(citedTitle({ title: 'A', whole: true })).toBe('A')
  })
})
