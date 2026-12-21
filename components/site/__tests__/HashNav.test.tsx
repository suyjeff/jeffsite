import React from 'react'
import { act, cleanup, fireEvent, render } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

const route = vi.hoisted(() => ({ pathname: '/' }))
vi.mock('next/router', () => ({ useRouter: () => route }))
vi.mock('next/link', () => ({
  default: React.forwardRef<HTMLAnchorElement, React.AnchorHTMLAttributes<HTMLAnchorElement>>((props, ref) => (
    <a ref={ref} {...props} />
  )),
}))

import HashNav, { LONG_HOVER_MS } from '../HashNav'

const setup = (pathname: string) => {
  route.pathname = pathname
  const { container } = render(<HashNav />)
  const nav = container.querySelector('nav')!
  const base = container.querySelector<HTMLElement>('.hashnav-base')!
  return { nav, base, isOpen: () => nav.hasAttribute('data-open') }
}

const mouse = { pointerType: 'mouse' }

beforeEach(() => vi.useFakeTimers())
afterEach(() => {
  cleanup()
  vi.useRealTimers()
})

describe('HashNav on home', () => {
  it('extends after a long hover and retracts on leave', () => {
    const { nav, isOpen } = setup('/')
    fireEvent.pointerEnter(nav, mouse)
    act(() => void vi.advanceTimersByTime(LONG_HOVER_MS - 1))
    expect(isOpen()).toBe(false)
    act(() => void vi.advanceTimersByTime(1))
    expect(isOpen()).toBe(true)
    fireEvent.pointerLeave(nav, mouse)
    expect(isOpen()).toBe(false)
  })

  it('does not extend if the pointer leaves first', () => {
    const { nav, isOpen } = setup('/')
    fireEvent.pointerEnter(nav, mouse)
    fireEvent.pointerLeave(nav, mouse)
    act(() => void vi.advanceTimersByTime(LONG_HOVER_MS * 2))
    expect(isOpen()).toBe(false)
  })

  it('stays open once clicked, until clicked again', () => {
    const { nav, base, isOpen } = setup('/')
    fireEvent.pointerEnter(nav, mouse)
    act(() => void vi.advanceTimersByTime(LONG_HOVER_MS))
    fireEvent.click(base)
    fireEvent.pointerLeave(nav, mouse)
    expect(isOpen()).toBe(true)
    expect(nav.hasAttribute('data-pinned')).toBe(true)
    expect(base.getAttribute('aria-expanded')).toBe('true')
    fireEvent.click(base)
    expect(isOpen()).toBe(false)
  })

  it('closes on a press outside and on Escape', () => {
    const { base, isOpen } = setup('/')
    fireEvent.click(base)
    expect(isOpen()).toBe(true)
    fireEvent.pointerDown(document.body)
    expect(isOpen()).toBe(false)
    fireEvent.click(base)
    fireEvent.keyDown(document, { key: 'Escape' })
    expect(isOpen()).toBe(false)
  })

  it('links to the pages, reachable only while open', () => {
    const { nav, base } = setup('/')
    const hrefs = () => [...nav.querySelectorAll('.hashnav-menu a')].map((a) => a.getAttribute('href'))
    expect(hrefs()).toEqual(['/about', '/projects', '/thoughts'])
    expect(nav.querySelector('.hashnav-menu a')!.getAttribute('tabindex')).toBe('-1')
    fireEvent.click(base)
    expect(nav.querySelector('.hashnav-menu a')!.hasAttribute('tabindex')).toBe(false)
  })
})

describe('HashNav elsewhere', () => {
  it('is only a way back, and never extends', () => {
    const { nav, base, isOpen } = setup('/writing/[slug]')
    expect(base.getAttribute('href')).toBe('/thoughts')
    expect(nav.querySelector('.hashnav-menu')).toBeNull()
    fireEvent.pointerEnter(nav, mouse)
    act(() => void vi.advanceTimersByTime(LONG_HOVER_MS * 2))
    fireEvent.click(base)
    expect(isOpen()).toBe(false)
  })

  it('goes home from a top-level page', () => {
    expect(setup('/about').base.getAttribute('href')).toBe('/')
  })
})
