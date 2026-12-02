/// <reference types="ember-source/types" />
// A table with every feature that owns a persistable state slice.
// Core comes from source: Vitest folds the macros only in core's `.ts` files, not in its dist.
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
} from '../../core/src/index.ts'

export const features = tableFeatures({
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

export const COLUMNS = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j']

export function makeTable() {
  return constructTable({
    features,
    columns: COLUMNS.map(id => ({ id, header: id, accessorFn: () => id })),
    data: [{ n: 0 }, { n: 1 }, { n: 2 }],
    getRowId: (row: { n: number }) => `r${row.n}`,
  })
}
