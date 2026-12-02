// @vitest-environment jsdom
import { describe, expect, it, vi } from 'vitest'
import { createCache, getValue } from '@glimmer/tracking/primitives/cache'
import { VirtualizerState } from '../src/ember/virtualizer-state'

// The Ember bridge: a Glimmer cache that reads the visible range recomputes when the range changes.
function setup(onChange = vi.fn()) {
  const el = document.createElement('div')
  // jsdom has no layout, so `scrollTop` does not keep a value: store it.
  let top = 0
  Object.defineProperty(el, 'scrollTop', { get: () => top, set: (v: number) => (top = v) })
  const state = new VirtualizerState<HTMLDivElement>({
    count: 1000,
    estimateSize: () => 50,
    overscan: 0,
    // jsdom has no layout and no ResizeObserver: give the viewport size directly.
    observeElementRect: (_instance, cb) => {
      cb({ width: 400, height: 200 })
    },
    onChange,
  })
  let runs = 0
  const firstIndex = createCache(() => {
    runs++
    return state.virtualItems[0]?.index
  })
  const scrollTo = (offset: number) => {
    el.scrollTop = offset
    el.dispatchEvent(new Event('scroll'))
  }
  return { el, state, firstIndex, scrollTo, runs: () => runs, onChange }
}

describe('VirtualizerState', () => {
  it('shows no items before a scroll element is attached', () => {
    const { state, firstIndex } = setup()
    expect(getValue(firstIndex)).toBeUndefined()
    expect(state.totalSize).toBe(50_000)
  })

  it('dirties tracked state when the visible range changes', () => {
    const { el, state, firstIndex, scrollTo, runs } = setup()
    state.attach(el)
    expect(getValue(firstIndex)).toBe(0)
    expect(state.virtualItems.length).toBeGreaterThan(0)
    const before = runs()

    scrollTo(5000)
    expect(getValue(firstIndex)).toBe(100)
    expect(runs()).toBe(before + 1)
  })

  it('does not recompute when nothing changed', () => {
    const { el, state, firstIndex, runs } = setup()
    state.attach(el)
    getValue(firstIndex)
    const before = runs()
    getValue(firstIndex)
    expect(runs()).toBe(before)
  })

  it('calls the onChange option of the caller', () => {
    const { el, state, scrollTo, onChange } = setup()
    state.attach(el)
    onChange.mockClear()
    scrollTo(5000)
    expect(onChange).toHaveBeenCalled()
    expect(onChange.mock.calls[0]![0]).toBe(state.virtualizer)
  })

  it('stops the scroll listener when the element is detached', () => {
    const { el, state, firstIndex, scrollTo } = setup()
    const detach = state.attach(el)
    getValue(firstIndex)
    detach()
    scrollTo(5000)
    expect(state.virtualizer.scrollElement).toBeNull()
    expect(getValue(firstIndex)).toBe(0)
  })

  it('applies new options and dirties tracked state', () => {
    const { el, state } = setup()
    state.attach(el)
    const total = createCache(() => state.totalSize)
    expect(getValue(total)).toBe(50_000)
    state.setOptions({ count: 10, estimateSize: () => 50 })
    expect(getValue(total)).toBe(500)
  })
})
