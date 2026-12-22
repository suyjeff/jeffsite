import React from 'react'
import { act, cleanup, render } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import ClippingFan from '../ClippingFan'
import { GUTTER_RIGHT_ID } from '../../site/SiteShell'

let frames: Map<number, FrameRequestCallback>
let nextId: number

/** Run the frames queued so far, as one screen refresh would. */
const frame = () =>
  act(() => {
    const due = [...frames.values()]
    frames.clear()
    due.forEach((cb) => cb(performance.now()))
  })

const isOpen = () => document.querySelector('.clip-fan')?.hasAttribute('data-open') ?? false

beforeEach(() => {
  frames = new Map()
  nextId = 1
  vi.stubGlobal('requestAnimationFrame', (cb: FrameRequestCallback) => {
    frames.set(nextId, cb)
    return nextId++
  })
  vi.stubGlobal('cancelAnimationFrame', (id: number) => frames.delete(id))
  const host = document.createElement('div')
  host.id = GUTTER_RIGHT_ID
  Object.defineProperty(host, 'clientWidth', { value: 400 })
  document.body.append(host)
})

afterEach(() => {
  cleanup()
  document.getElementById(GUTTER_RIGHT_ID)?.remove()
  vi.unstubAllGlobals()
})

describe('ClippingFan', () => {
  it('opens two frames after the row is hovered and closes when it is left', () => {
    const { rerender } = render(<ClippingFan set="ralph-lauren" open />)
    frame()
    expect(isOpen()).toBe(false)
    frame()
    expect(isOpen()).toBe(true)
    rerender(<ClippingFan set="ralph-lauren" open={false} />)
    expect(isOpen()).toBe(false)
  })

  it.each([0, 1])('stays closed when the row is left after %i frames', (count) => {
    const { rerender } = render(<ClippingFan set="ralph-lauren" open />)
    for (let i = 0; i < count; i++) frame()
    rerender(<ClippingFan set="ralph-lauren" open={false} />)
    for (let i = 0; i < 3; i++) frame()
    expect(isOpen()).toBe(false)
  })
})
