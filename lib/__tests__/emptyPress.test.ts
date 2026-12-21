// @vitest-environment jsdom
import { describe, expect, it } from 'vitest'
import { isEmptyTarget } from '../emptyPress'

const html = (s: string) => {
  document.body.innerHTML = s
  return document.body
}

describe('isEmptyTarget', () => {
  it('treats wrappers with no text of their own as empty', () => {
    html('<main><ul id="u"><li><p>Datadog</p></li></ul></main>')
    expect(isEmptyTarget(document.getElementById('u')!)).toBe(true)
    expect(isEmptyTarget(document.body)).toBe(true)
  })
  it('leaves text, links and controls alone', () => {
    html('<p id="p">Hello</p><a id="a" href="/x"><span id="s"></span></a><button id="b"></button>')
    expect(isEmptyTarget(document.getElementById('p')!)).toBe(false)
    expect(isEmptyTarget(document.getElementById('s')!)).toBe(false)
    expect(isEmptyTarget(document.getElementById('b')!)).toBe(false)
  })
})
