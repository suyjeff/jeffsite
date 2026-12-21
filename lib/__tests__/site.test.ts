import { describe, expect, it } from 'vitest'
import { parentOf } from '../site'

describe('parentOf', () => {
  it('is one level up', () => {
    expect(parentOf('/')).toBeNull()
    expect(parentOf('/about')).toBe('/')
    expect(parentOf('/projects')).toBe('/')
    expect(parentOf('/thoughts')).toBe('/')
    expect(parentOf('/writing/[slug]')).toBe('/thoughts')
    expect(parentOf('/clippings/basketball')).toBe('/thoughts')
  })
})
