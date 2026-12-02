// A table with every feature that owns a persistable state slice, for the state tests.
import {
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  emberReactivityBindings,
  filterFn_includesString,
  globalFilteringFeature,
  rowExpandingFeature,
  rowPaginationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import type { GridState } from '@ember-lattice/state'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  globalFilteringFeature,
  rowExpandingFeature,
  rowPaginationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  filterFns: { includesString: filterFn_includesString },
})

export function makeFullTable() {
  return constructTable({
    features,
    columns: ['a', 'b', 'c', 'd'].map(id => ({ id, header: id, accessorFn: () => id })),
    data: [{ n: 0 }, { n: 1 }, { n: 2 }],
    getRowId: (row: { n: number }) => `r${row.n}`,
  })
}

/** A value other than the default for each table key. */
export const everyKey: GridState = {
  v: 1,
  columnOrder: ['d', 'c', 'b', 'a'],
  columnPinning: { start: ['a'], end: ['d'] },
  columnSizing: { b: 180 },
  columnVisibility: { c: false },
  sorting: [{ id: 'b', desc: true }],
  columnFilters: [{ id: 'a', value: 'x' }],
  globalFilter: 'find me',
  grouping: ['c'],
  expanded: { r1: true },
  rowSelection: { r2: true },
  pagination: { pageIndex: 1, pageSize: 25 },
}
