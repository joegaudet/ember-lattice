import { describe, expect, it } from 'vitest'
import { tracked } from '@glimmer/tracking'
import { createCache, getValue } from '@glimmer/tracking/primitives/cache'

// Spike S1: Glimmer tracking runs headless, so engine tests run in Vitest.
describe('headless Glimmer tracking', () => {
  it('recomputes a cache only after a tracked input changes', () => {
    class Box {
      @tracked n = 1
    }
    const box = new Box()
    let runs = 0
    const doubled = createCache(() => {
      runs++
      return box.n * 2
    })
    expect(getValue(doubled)).toBe(2)
    expect(getValue(doubled)).toBe(2)
    expect(runs).toBe(1)
    box.n = 5
    expect(getValue(doubled)).toBe(10)
    expect(runs).toBe(2)
  })
})
