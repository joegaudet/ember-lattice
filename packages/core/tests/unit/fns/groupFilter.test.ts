import { describe, expect, it } from 'vitest'
import {
  columnFilteringFeature,
  columnGroupingFeature,
  constructTable,
  createFilteredRowModel,
  createGroupedRowModel,
  filterFn_groupKeys,
} from '../../../src/index.ts'
import { testFeatures } from '../../fixtures/features.ts'

const data = [
  { country: 'CA', city: 'Toronto', n: 1 },
  { country: 'CA', city: 'Montreal', n: 2 },
  { country: 'US', city: 'Boston', n: 3 },
  { country: 'US', city: 'Austin', n: 4 },
  { country: 'MX', city: 'Leon', n: 5 },
]

function table() {
  const features = testFeatures({
    columnFilteringFeature,
    columnGroupingFeature,
    filteredRowModel: createFilteredRowModel(),
    groupedRowModel: createGroupedRowModel(),
  })
  return constructTable({
    features,
    data,
    columns: [
      { accessorKey: 'country', filterFn: filterFn_groupKeys },
      { accessorKey: 'city' },
      { accessorKey: 'n' },
    ],
    initialState: { grouping: ['country', 'city'] },
  })
}

describe('filterFn_groupKeys', () => {
  it('keeps the groups whose key path starts with a chosen path', () => {
    const t = table()
    t.setColumnFilters([{ id: 'country', value: [['US'], ['CA', 'Toronto']] }])
    const groups = t.getGroupedRowModel().rows
    expect(groups.map(g => g.groupingValue)).toEqual(['CA', 'US'])
    expect(groups[0]!.subRows.map(g => g.groupingValue)).toEqual(['Toronto'])
    expect(groups[1]!.subRows.map(g => g.groupingValue)).toEqual(['Boston', 'Austin'])
  })

  it('compares a key with the grouping value, and an empty list removes the filter', () => {
    const t = table()
    t.setColumnFilters([{ id: 'country', value: [['MX', 'Leon']] }])
    expect(t.getFilteredRowModel().rows.map(r => r.original.n)).toEqual([5])
    t.setColumnFilters([{ id: 'country', value: [] }])
    expect(t.atoms.columnFilters.get()).toEqual([])
  })
})
