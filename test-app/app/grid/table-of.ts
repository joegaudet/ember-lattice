// Typed views of the table of a template-form grid (ADR 0028). A chrome block (`grid.table`) and
// a state host (`host.table`) give the table as a `GridTable`: a structural type with only the
// part that the grid reads. The UI components, `rangeSummary` and `persistGridState` type their
// table with more of the engine API, so Glint refuses the `GridTable`. The table is the engine
// table, so these helpers give it the type that the consumer needs. They fill a type gap of the
// template form: remove them when the grid gives its table a wider type.
import type { GridStateHandle, GridTable } from '@ember-lattice/ember'
import type { TableHost } from '@ember-lattice/state'
import type { UiColumn, UiTable } from '@ember-lattice/ui'
import { rangeSummary } from '@ember-lattice/editing'
import type { DemoTable } from './fixtures.ts'

/** The table of the grid, for the `@table` of a UI component. */
export const uiTable = (table: GridTable): UiTable => table as unknown as UiTable

/** A column of the table of the grid, for the `@column` of a UI filter. It throws when the grid
 * has no column with the ID. */
export function uiColumn(table: GridTable, id: string): UiColumn {
  const column = uiTable(table).getColumn?.(id)
  if (!column) throw new Error(`the grid has no column "${id}"`)
  return column
}

/** The summary of the selected cell ranges of the grid (`rangeSummary` of the editing package). */
export const rangeSummaryOf = (table: GridTable) =>
  rangeSummary(table as unknown as Parameters<typeof rangeSummary>[0])

/** The state host of a grid, for `persistGridState(host, options)`. */
export const persistHost = (host: GridStateHandle): TableHost => host as unknown as TableHost

/**
 * The table of a demo grid (`<DemoColumns>` and no `@features`), for a test that reads or writes
 * the table state. The table has the features of `makeTable`. It throws before the grid renders.
 */
export function demoTable(host: GridStateHandle): DemoTable {
  const table = host.table
  if (!table) throw new Error('the grid has not rendered')
  return table as unknown as DemoTable
}
