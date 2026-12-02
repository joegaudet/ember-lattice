import { describe, expect, it, vi } from 'vitest'
import { createCache, getValue } from '@glimmer/tracking/primitives/cache'
import { Atom, batch, createAtom, derived, shallow, untrack } from '../../src/reactivity/atom.ts'

// Spike S1: the Lattice atom. It replaces the `@tanstack/store` atom with Glimmer tags.
describe('Atom', () => {
  it('reads, writes and accepts an updater function', () => {
    const atom = new Atom(1)
    expect(atom.get()).toBe(1)
    atom.set(2)
    expect(atom.get()).toBe(2)
    atom.set(prev => prev + 10)
    expect(atom.get()).toBe(12)
  })

  it('has methods that work unbound, as @tanstack/store atoms do', () => {
    const atom = new Atom(1)
    const { get, set, subscribe } = atom
    const listener = vi.fn()
    subscribe(listener)
    set(2)
    expect(get()).toBe(2)
    expect(listener).toHaveBeenCalledWith(2)
  })

  it('invalidates a Glimmer cache that read it', () => {
    const atom = new Atom(1)
    let runs = 0
    const cache = createCache(() => {
      runs++
      return atom.get() * 2
    })
    expect(getValue(cache)).toBe(2)
    expect(getValue(cache)).toBe(2)
    expect(runs).toBe(1)
    atom.set(5)
    expect(getValue(cache)).toBe(10)
    expect(runs).toBe(2)
  })

  it('does not dirty the tag when compare says the value is equal', () => {
    const atom = new Atom({ a: 1 }, { compare: shallow })
    let runs = 0
    const cache = createCache(() => {
      runs++
      return atom.get()
    })
    getValue(cache)
    atom.set({ a: 1 })
    getValue(cache)
    expect(runs).toBe(1)
  })

  it('notifies subscribers on a real change only, until unsubscribe', () => {
    const atom = createAtom(1)
    const listener = vi.fn()
    const sub = atom.subscribe(listener)
    atom.set(1)
    expect(listener).not.toHaveBeenCalled()
    atom.set(2)
    expect(listener).toHaveBeenCalledWith(2)
    sub.unsubscribe()
    atom.set(3)
    expect(listener).toHaveBeenCalledTimes(1)
  })
})

describe('derived', () => {
  it('computes lazily and recomputes only when an input changes', () => {
    const a = createAtom(1)
    const b = createAtom(2)
    const fn = vi.fn(() => a.get() + b.get())
    const sum = derived(fn)
    expect(fn).not.toHaveBeenCalled()
    expect(sum.get()).toBe(3)
    expect(sum.get()).toBe(3)
    expect(fn).toHaveBeenCalledTimes(1)
    b.set(5)
    expect(sum.get()).toBe(6)
    expect(fn).toHaveBeenCalledTimes(2)
  })

  it('createAtom(fn) makes a derived atom, and gives it the previous value', () => {
    const a = createAtom(1)
    const seen: Array<number | undefined> = []
    const d = createAtom((prev?: number) => {
      seen.push(prev)
      return a.get() * 3
    })
    expect(d.get()).toBe(3)
    a.set(2)
    expect(d.get()).toBe(6)
    expect(seen).toEqual([undefined, 3])
  })

  it('keeps the previous reference when compare says the value is equal', () => {
    const a = createAtom(1)
    const b = createAtom('x')
    const snapshot = derived(() => ({ a: a.get(), b: b.get() }), { compare: shallow })
    const first = snapshot.get()
    b.set('y')
    b.set('x')
    expect(snapshot.get()).toBe(first)
    a.set(2)
    expect(snapshot.get()).not.toBe(first)
  })

  it('notifies a subscriber when its value changes', () => {
    const a = createAtom(1)
    const doubled = derived(() => a.get() * 2)
    const listener = vi.fn()
    const sub = doubled.subscribe(listener)
    a.set(4)
    expect(listener).toHaveBeenCalledWith(8)
    sub.unsubscribe()
    a.set(5)
    expect(listener).toHaveBeenCalledTimes(1)
  })
})

describe('batch', () => {
  it('notifies subscribers once, after the outermost batch', () => {
    const a = createAtom(1)
    const b = createAtom(2)
    const sum = derived(() => a.get() + b.get())
    const listener = vi.fn()
    sum.subscribe(listener)
    batch(() => {
      a.set(10)
      batch(() => b.set(20))
      expect(listener).not.toHaveBeenCalled()
    })
    expect(listener).toHaveBeenCalledTimes(1)
    expect(listener).toHaveBeenCalledWith(30)
  })
})

describe('untrack', () => {
  it('reads an atom without making the outer cache depend on it', () => {
    const tracked = createAtom(1)
    const hidden = createAtom(1)
    let runs = 0
    const cache = createCache(() => {
      runs++
      return tracked.get() + untrack(() => hidden.get())
    })
    getValue(cache)
    hidden.set(2)
    getValue(cache)
    expect(runs).toBe(1)
    tracked.set(2)
    expect(getValue(cache)).toBe(4)
  })
})

describe('shallow', () => {
  it('compares one level of keys', () => {
    expect(shallow({ a: 1, b: 'x' }, { a: 1, b: 'x' })).toBe(true)
    expect(shallow({ a: 1 }, { a: 1, b: 2 })).toBe(false)
    expect(shallow({ a: [] }, { a: [] })).toBe(false)
    expect(shallow([1, 2], [1, 2])).toBe(true)
    expect(shallow(1, 1)).toBe(true)
    expect(shallow(null, {})).toBe(false)
  })
})
