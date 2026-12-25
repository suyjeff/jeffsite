import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import ResumeLink from '../ResumeLink'

beforeEach(() => {
  // Reduced motion: the viewer fades instead of flying, and the link doesn't bounce (jsdom has no Element.animate).
  vi.stubGlobal('matchMedia', () => ({ matches: true }))
  // jsdom never loads images.
  HTMLImageElement.prototype.decode = () => Promise.resolve()
})
afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

const link = () => screen.getByRole('link', { name: 'Resumé' })

describe('the résumé viewer', () => {
  it('leaves focus alone when the page loads', () => {
    render(<ResumeLink>Resumé</ResumeLink>)
    expect(document.activeElement).toBe(document.body)
  })

  it('takes focus when it opens, and gives it back to the link after Escape', async () => {
    render(<ResumeLink>Resumé</ResumeLink>)
    fireEvent.click(link())
    const dialog = await screen.findByRole('dialog')
    expect(document.activeElement).toBe(dialog)
    await waitFor(() => expect(dialog.getAttribute('data-phase')).toBe('open'))
    fireEvent.keyDown(document, { key: 'Escape' })
    await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull())
    expect(document.activeElement).toBe(link())
  })
})
