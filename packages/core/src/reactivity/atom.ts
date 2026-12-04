// Lattice reactivity: the Ember-native replacement for the `@tanstack/store` atoms that
// TanStack Table builds its state on. See docs/adr/0001-reactivity-atoms/index.html (spike S1).
//
// - A writable `Atom` holds one Glimmer tag. A read consumes the tag, a write dirties it.
// - A `derived` atom is a Glimmer cache, so it recomputes only after an input tag changes.
// - Glimmer tags only pull. `subscribe` adds the push path: after a write (or at the end of the
//   outermost `batch`), each subscription reads its atom again and calls its listener when the
//   value changed.
import { consumeTag, createTag, dirtyTag, untrack } from '@glimmer/validator'
import { createCache, getValue } from '@glimmer/tracking/primitives/cache'

export { untrack }

export interface Subscription {
  unsubscribe: () => void
}

export type Listener<T> = (value: T) => void

export interface AtomOptions<T> {
  /** Returns true when two values are equal. A write of an equal value changes nothing. */
  compare?: (prev: T, next: T) => boolean
}

export interface ReadonlyAtom<T> {
  get: () => T
  subscribe: (listener: Listener<T>) => Subscription
}

export interface WritableAtom<T> extends ReadonlyAtom<T> {
  set: (next: T | ((prev: T) => T)) => void
}

/** The store shape: an atom with a `state` getter (and `setState` when it is writable). */
export interface ReadonlyStore<T> extends ReadonlyAtom<T> {
  readonly state: T
}

export interface Store<T> extends WritableAtom<T> {
  readonly state: T
  setState: WritableAtom<T>['set']
}

const watchers = new Set<() => void>()
let batchDepth = 0
let flushing = false
let pending = false

function notify(): void {
  if (watchers.size === 0) return
  if (batchDepth > 0 || flushing) {
    pending = true
    return
  }
  flushing = true
  try {
    do {
      pending = false
      for (const watcher of Array.from(watchers)) watcher()
    } while (pending)
  } finally {
    flushing = false
  }
}

function subscribe<T>(atom: ReadonlyAtom<T>, listener: Listener<T>): Subscription {
  let last = untrack(() => atom.get())
  const watcher = () => {
    const next = untrack(() => atom.get())
    if (Object.is(last, next)) return
    last = next
    listener(next)
  }
  watchers.add(watcher)
  return { unsubscribe: () => void watchers.delete(watcher) }
}

/**
 * Runs `fn` and holds subscriber notifications until the outermost batch ends. Glimmer itself
 * needs no batch: a write only dirties a tag, and the render that follows reads all writes.
 */
export function batch(fn: () => void): void {
  batchDepth++
  try {
    fn()
  } finally {
    batchDepth--
    if (batchDepth === 0 && pending) {
      pending = false
      notify()
    }
  }
}

/** A writable value on one Glimmer tag. */
export class Atom<T> implements WritableAtom<T> {
  #tag = createTag()
  #value: T
  #compare: (prev: T, next: T) => boolean

  constructor(value: T, options?: AtomOptions<T>) {
    this.#value = value
    this.#compare = options?.compare ?? Object.is
  }

  // Bound fields, not prototype methods: the engine passes `atom.get` around unbound.
  get = (): T => {
    consumeTag(this.#tag)
    return this.#value
  }

  set = (next: T | ((prev: T) => T)): void => {
    const value = typeof next === 'function' ? (next as (prev: T) => T)(this.#value) : next
    if (this.#compare(this.#value, value)) return
    this.#value = value
    dirtyTag(this.#tag)
    notify()
  }

  subscribe = (listener: Listener<T>): Subscription => subscribe(this, listener)
}

class Derived<T> implements ReadonlyAtom<T> {
  #cache: ReturnType<typeof createCache<T>>
  #value: T | undefined
  #hasValue = false

  constructor(fn: (prev?: T) => T, options?: AtomOptions<T>) {
    const compare = options?.compare ?? Object.is
    this.#cache = createCache(() => {
      const next = fn(this.#value)
      // Keep the old reference when the value is equal, so readers see a stable snapshot.
      if (!this.#hasValue || !compare(this.#value as T, next)) {
        this.#value = next
        this.#hasValue = true
      }
      return this.#value as T
    })
  }

  get = (): T => getValue(this.#cache) as T

  subscribe = (listener: Listener<T>): Subscription => subscribe(this, listener)
}

/** A lazy, cached computation over other atoms (a Glimmer cache). */
export function derived<T>(fn: (prev?: T) => T, options?: AtomOptions<T>): ReadonlyAtom<T> {
  return new Derived(fn, options)
}

/** `@tanstack/store`'s `createAtom` shape: a function makes a derived atom, a value a writable one. */
export function createAtom<T>(fn: (prev?: T) => T, options?: AtomOptions<T>): ReadonlyAtom<T>
export function createAtom<T>(value: T, options?: AtomOptions<T>): Atom<T>
export function createAtom<T>(
  valueOrFn: T | ((prev?: T) => T),
  options?: AtomOptions<T>,
): Atom<T> | ReadonlyAtom<T> {
  return typeof valueOrFn === 'function'
    ? derived(valueOrFn as (prev?: T) => T, options)
    : new Atom(valueOrFn, options)
}

/** True when both values are equal, or are objects with the same own keys and equal values. */
export function shallow<T>(a: T, b: T): boolean {
  if (Object.is(a, b)) return true
  if (typeof a !== 'object' || a === null || typeof b !== 'object' || b === null) return false
  const keysA = Reflect.ownKeys(a)
  if (keysA.length !== Reflect.ownKeys(b).length) return false
  return keysA.every(
    key =>
      Object.prototype.hasOwnProperty.call(b, key) &&
      Object.is((a as Record<PropertyKey, unknown>)[key], (b as Record<PropertyKey, unknown>)[key]),
  )
}
