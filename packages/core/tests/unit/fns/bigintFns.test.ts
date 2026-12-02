import { describe, expect, it } from 'vitest'
import {
  constructTable,
  createFilteredRowModel,
  createSortedRowModel,
  columnFilteringFeature,
  rowSortingFeature,
  filterFn_bigintEquals,
  filterFn_bigintGreaterThan,
  filterFn_bigintInRange,
  filterFn_bigintLessThanOrEqualTo,
  sortFn_bigint,
} from '../../../src/index.ts'
import { testFeatures } from '../../fixtures/features.ts'

const big = 2n ** 64n
const data = [{ id: big + 2n }, { id: 5n }, { id: big }, { id: -1n }, { id: null }]

function table() {
  const features = testFeatures({
    columnFilteringFeature,
    rowSortingFeature,
    filteredRowModel: createFilteredRowModel(),
    sortedRowModel: createSortedRowModel(),
  })
  return constructTable({
    features,
    data,
    columns: [{ accessorKey: 'id', sortFn: sortFn_bigint, filterFn: filterFn_bigintInRange }],
  })
}

const ids = (rows: { original: { id: bigint | null } }[]) => rows.map(r => r.original.id)

describe('bigint fns', () => {
  it('sorts bigint values past the safe integer range, nulls last', () => {
    const t = table()
    t.setSorting([{ id: 'id', desc: false }])
    expect(ids(t.getSortedRowModel().rows)).toEqual([-1n, 5n, big, big + 2n, null])
  })

  it('filters a bigint range with open ends, from bigint, number or text bounds', () => {
    const t = table()
    t.setColumnFilters([{ id: 'id', value: [String(big), null] }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([big + 2n, big])
    t.setColumnFilters([{ id: 'id', value: [0, 5n] }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([5n])
  })

  it('compares with the scalar bigint filters', () => {
    const row = (id: unknown) => ({ getValue: () => id }) as never
    expect(filterFn_bigintEquals(row(big), 'id', big)).toBe(true)
    expect(filterFn_bigintEquals(row(big + 1n), 'id', big)).toBe(false)
    expect(filterFn_bigintGreaterThan(row(big + 1n), 'id', big)).toBe(true)
    expect(filterFn_bigintLessThanOrEqualTo(row(big), 'id', big)).toBe(true)
    expect(filterFn_bigintGreaterThan(row(null), 'id', 0n)).toBe(false)
    expect(filterFn_bigintGreaterThan(row('abc'), 'id', 0n)).toBe(false)
  })
})
