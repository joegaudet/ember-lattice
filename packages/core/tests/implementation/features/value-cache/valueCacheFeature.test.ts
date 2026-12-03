// The value cache (ADR 0019). The measurement runs at a small scale so the suite stays fast. For
// the ADR numbers (100k rows), run:
//   LATTICE_VALUE_CACHE_ROWS=100000 pnpm vitest run packages/core/tests/implementation/features/value-cache
import { describe, expect, it, vi } from 'vitest'
import {
  calculatedColumnsFeature,
  constructTable,
  createSortedRowModel,
  rowSortingFeature,
  valueCacheFeature,
} from '../../../../src/index.ts'
import { testFeatures } from '../../../fixtures/features.ts'

interface Item {
  id: number
  price: number
  qty: number
}

const makeData = (n: number): Item[] =>
  Array.from({ length: n }, (_, i) => ({ id: i, price: (i * 7) % 101, qty: (i * 3) % 13 }))

function makeTable(data: Item[], cache: boolean, accessor = (r: Item) => r.price * r.qty) {
  const features = testFeatures({
    calculatedColumnsFeature,
    rowSortingFeature,
    sortedRowModel: createSortedRowModel(),
    ...(cache ? { valueCacheFeature } : {}),
  })
  return constructTable({
    features,
    data,
    columns: [
      { accessorKey: 'price' },
      { accessorKey: 'qty' },
      { id: 'total', accessorFn: accessor },
      { id: 'score', expression: 'ROUND(IF(qty > 6, total * 1.1, total / 2 + price), 2)' },
    ],
  })
}

describe('valueCacheFeature', () => {
  it('keeps accessor results across a row model rebuild, for rows that did not change', () => {
    const data = makeData(3)
    const accessor = vi.fn((r: Item) => r.price * r.qty)
    const t = makeTable(data, true, accessor)
    const read = () => t.getCoreRowModel().rows.map(r => r.getValue('total'))
    const first = read()
    expect(accessor).toHaveBeenCalledTimes(3)

    // A new row object is a new row version: only that row runs the accessor again.
    const next = [...data]
    next[1] = { ...data[1]!, qty: 100 }
    t.setOptions(old => ({ ...old, data: next }))
    const second = read()
    expect(accessor).toHaveBeenCalledTimes(4)
    expect(second).toEqual([first[0], next[1]!.price * 100, first[2]])
  })

  it('caches calculated columns, whatever the feature order', () => {
    const t = makeTable(makeData(2), true)
    // Row 1: price 7, qty 3, total 21. qty <= 6, so the score is 21 / 2 + 7.
    expect(t.getCoreRowModel().rows[1]!.getValue('score')).toBe(17.5)
  })

  it('forgets one row, or all rows, when the row object changes in place', () => {
    const data = makeData(2)
    const accessor = vi.fn((r: Item) => r.price * r.qty)
    const t = makeTable(data, true, accessor)
    const total = () => t.getCoreRowModel().rows.map(r => r.getValue('total'))
    total()
    data[0]!.qty = 1000
    t.invalidateRowValues(data[0])
    t.setOptions(old => ({ ...old, data: [...data] }))
    expect(total()[0]).toBe(data[0]!.price * 1000)
    expect(accessor).toHaveBeenCalledTimes(3)
    t.invalidateRowValues()
    t.setOptions(old => ({ ...old, data: [...data] }))
    total()
    expect(accessor).toHaveBeenCalledTimes(5)
  })

  it('measures the value reads after a one-row change, with and without the cache', () => {
    const rows = Number(process.env['LATTICE_VALUE_CACHE_ROWS'] ?? 20_000)
    // A sort, a filter or an aggregate reads the value of each row. The row model rebuild is the
    // same with and without the cache, so it runs before the clock starts. The median of 5 runs
    // is less open to other jobs on the machine. The accessor call count does not change with
    // the load.
    const run = (cache: boolean) => {
      let calls = 0
      const data = makeData(rows)
      const t = makeTable(data, cache, r => (calls++, r.price * r.qty))
      const readAll = () => {
        let sum = 0
        for (const r of t.getCoreRowModel().rows) {
          sum += (r.getValue('total') as number) + (r.getValue('score') as number)
        }
        return sum
      }
      readAll()
      const next = [...data]
      next[rows >> 1] = { ...data[rows >> 1]!, qty: 5 }
      t.setOptions(old => ({ ...old, data: next }))
      t.getCoreRowModel()
      calls = 0
      const t0 = performance.now()
      const sum = readAll()
      return { ms: performance.now() - t0, sum, calls }
    }
    const median = (cache: boolean) => {
      const runs = Array.from({ length: 5 }, () => run(cache))
      const ms = runs.map(r => r.ms).sort((a, b) => a - b)[2]!
      return { ...runs[0]!, ms }
    }
    const without = median(false)
    const withCache = median(true)
    expect(withCache.sum).toBe(without.sum)
    // Without the cache, the score expression calls the total accessor a second time.
    expect(without.calls).toBe(2 * rows)
    expect(withCache.calls).toBe(1)
    console.log(
      `value cache, ${rows} rows, read 2 computed columns after one row changed (median of 5): ` +
        `${without.ms.toFixed(1)} ms and ${without.calls} accessor calls without, ` +
        `${withCache.ms.toFixed(1)} ms and ${withCache.calls} with the cache`,
    )
  }, 300_000)
})
