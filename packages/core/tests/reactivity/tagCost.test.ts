// Spike S1: tag cost (see docs/adr/0001-reactivity-atoms/index.html).
// It compares an atom on a `@tracked` field, an atom on a raw Glimmer tag, and the Lattice
// `Atom` (a raw tag with bound methods), and one tag per
// cell (ROWS x 10 columns) with one tag per row. The default scale is small so the suite stays
// fast. For the ADR numbers (1M cell tags), run:
//   LATTICE_S1_ROWS=100000 NODE_OPTIONS=--expose-gc pnpm vitest run packages/core/tests/reactivity/tagCost
import { getHeapStatistics } from 'node:v8'
import { describe, expect, it } from 'vitest'
import { tracked } from '@glimmer/tracking'
import { consumeTag, createTag, dirtyTag } from '@glimmer/validator'
import { createCache, getValue } from '@glimmer/tracking/primitives/cache'
import { Atom } from '../../src/reactivity/atom.ts'

const { env } = process
const ROWS = Number(env['LATTICE_S1_ROWS'] ?? 10_000)
const COLS = 10

class TrackedAtom<T> {
  @tracked value: T
  constructor(value: T) {
    this.value = value
  }
  get(): T {
    return this.value
  }
  set(next: T): void {
    this.value = next
  }
}

// A raw tag with prototype methods. Lattice `Atom` is the same, but with bound methods.
class TagAtom<T> {
  #tag = createTag()
  #value: T
  constructor(value: T) {
    this.#value = value
  }
  get(): T {
    consumeTag(this.#tag)
    return this.#value
  }
  set(next: T): void {
    this.#value = next
    dirtyTag(this.#tag)
  }
}

type AnyAtom = { get(): number; set(n: number): void }

function measure(make: (n: number) => AnyAtom, count: number) {
  ;(globalThis as { gc?: () => void }).gc?.()
  const heapBefore = getHeapStatistics().used_heap_size
  const t0 = performance.now()
  const atoms = Array.from({ length: count }, (_, i) => make(i))
  const build = performance.now() - t0
  const cache = createCache(() => {
    let sum = 0
    for (let i = 0; i < atoms.length; i++) sum += atoms[i]!.get()
    return sum
  })
  const t1 = performance.now()
  getValue(cache)
  const firstRead = performance.now() - t1
  const t2 = performance.now()
  getValue(cache)
  const cleanRead = performance.now() - t2
  atoms[count >> 1]!.set(-1)
  const t3 = performance.now()
  getValue(cache)
  const readAfterWrite = performance.now() - t3
  const heapMB = (getHeapStatistics().used_heap_size - heapBefore) / 1024 / 1024
  return { build, heapMB, firstRead, cleanRead, readAfterWrite }
}

describe('S1 tag cost', () => {
  const makers = {
    '@tracked': (n: number) => new TrackedAtom(n),
    'raw tag': (n: number) => new TagAtom(n),
    Atom: (n: number) => new Atom(n),
  }

  it('one tag per row costs less than one tag per cell, for both atom bodies', () => {
    for (const [name, make] of Object.entries(makers)) {
      const perCell = measure(make, ROWS * COLS)
      const perRow = measure(make, ROWS)
      for (const [shape, r] of [
        ['1 tag per cell', perCell],
        ['1 tag per row', perRow],
      ] as const) {
        console.log(
          `[S1] ${name.padEnd(9)} ${shape.padEnd(15)} tags=${String(shape === '1 tag per row' ? ROWS : ROWS * COLS).padStart(7)} ` +
            `build=${r.build.toFixed(0)}ms heap=+${r.heapMB.toFixed(0)}MB ` +
            `firstRead=${r.firstRead.toFixed(1)}ms cleanRead=${r.cleanRead.toFixed(3)}ms ` +
            `readAfter1Write=${r.readAfterWrite.toFixed(1)}ms`,
        )
      }
      // Revalidation is O(tags consumed), so 10x fewer tags must be faster to read again.
      expect(perRow.readAfterWrite).toBeLessThan(perCell.readAfterWrite)
    }
  }, 120_000)
})
