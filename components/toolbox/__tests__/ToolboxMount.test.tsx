import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { prefs, resetPrefsForTests, STORAGE_KEY } from '../../../lib/prefs'
import Home from '../../../pages/index'
import ToolboxMount, { SECRET } from '../ToolboxMount'

const route = vi.hoisted(() => ({ pathname: '/' }))
vi.mock('next/router', () => ({ useRouter: () => route }))
vi.mock('../../../lib/sound', () => ({ sound: { play: vi.fn() } }))

const type = (word: string) => [...word].forEach((key) => fireEvent.keyDown(document.body, { key }))
const toolbox = () => screen.queryByRole('group', { name: 'Toolbox', hidden: true })

beforeEach(() => {
  localStorage.clear()
  resetPrefsForTests()
  route.pathname = '/'
})
afterEach(cleanup)

describe('unlocking the toolbox', () => {
  it('appears in the y2k era once the secret is typed on the home page, and stays unlocked', () => {
    render(<ToolboxMount />)
    expect(toolbox()).toBeNull()
    type(SECRET)
    expect(toolbox()).not.toBeNull()
    expect(prefs.get().era).toBe('y2k')
    expect(JSON.parse(localStorage.getItem(STORAGE_KEY)!).toolboxUnlocked).toBe(true)
  })

  it('appears when "designer" is pressed in the home page intro', () => {
    render(
      <>
        <Home />
        <ToolboxMount />
      </>,
    )
    fireEvent.click(screen.getByRole('button', { name: 'designer' }))
    expect(toolbox()).not.toBeNull()
    expect(prefs.get()).toMatchObject({ era: 'y2k', toolboxUnlocked: true })
  })

  it('leaves "designer" as plain text once unlocked', () => {
    prefs.set({ toolboxUnlocked: true })
    render(<Home />)
    expect(screen.queryByRole('button', { name: 'designer' })).toBeNull()
    expect(screen.getByText(/product designer at Datadog/)).toBeTruthy()
  })

  it('ignores the secret on other pages', () => {
    route.pathname = '/about'
    render(<ToolboxMount />)
    type(SECRET)
    expect(toolbox()).toBeNull()
  })

  it('backs out one level at a time on Escape', () => {
    render(<ToolboxMount />)
    type(SECRET)
    const root = document.querySelector('.tb')!
    fireEvent.click(document.querySelector('.tb-button')!)
    fireEvent.click(document.querySelector('[data-tool="swatch"]')!)
    expect(root.getAttribute('data-panel')).toBe('swatch')
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(root.hasAttribute('data-panel')).toBe(false)
    expect(root.hasAttribute('data-open')).toBe(true)
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(root.hasAttribute('data-open')).toBe(false)
  })
})
