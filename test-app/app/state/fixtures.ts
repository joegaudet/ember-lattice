// A grid with every feature that owns a persistable state slice, for the state tests.
import {
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  emberReactivityBindings,
  filterFn_includesString,
  globalFilteringFeature,
  rowExpandingFeature,
  rowPaginationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import type { Table } from '@ember-lattice/core'
import type { GridState } from '@ember-lattice/state'

/** Every feature that owns a persistable state slice, for `@features`. */
export const fullFeatures = tableFeatures({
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

export interface FullRow {
  n: number
}

/** The rows of the full grid, for `@data`. */
export const FULL_ROWS: FullRow[] = [{ n: 0 }, { n: 1 }, { n: 2 }]

/** The ID of a row of the full grid, for `@getRowId`: `r0`, `r1` or `r2`. */
export const fullRowId = (row: FullRow) => `r${row.n}`

/** The value of each column of the full grid: the ID of the column. */
export const letterOf = { a: () => 'a', b: () => 'b', c: () => 'c', d: () => 'd' }

/** The table of the full grid. */
export type FullTable = Table<typeof fullFeatures, FullRow>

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
