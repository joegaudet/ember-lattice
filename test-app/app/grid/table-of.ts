// Helpers for the table of a template-form grid (ADR 0028). A chrome block (`grid.table`) and a
// state host (`host.table`) give the engine table (`GridEngineTable`): a UI component and
// `persistGridState` take it as it is. Its features are not known, so a feature method of the
// engine (the cell ranges, the sort state of a demo table) needs one of the views below.
import type { Table } from '@ember-lattice/core'
import type { GridEngineTable, GridStateHandle } from '@ember-lattice/ember'
import type { UiColumn, UiTable } from '@ember-lattice/ui'
import { rangeSummary } from '@ember-lattice/editing'
import type { DemoTable } from './fixtures.ts'
import type { SalesTable } from '../charts/fixtures.ts'
import type { ServerTable } from '../data/fixtures.ts'
import type { FullTable } from '../state/fixtures.ts'
import type { ItemTable, rangeFeatures } from '../editing/fixtures.ts'
import type { OrderTable, features } from '../ui/fixtures.ts'

/** A column of the table of the grid, for the `@column` of a UI filter. It throws when the grid
 * has no column with the ID. */
export function uiColumn(table: UiTable, id: string): UiColumn {
  const column = table.getColumn?.(id)
  if (!column) throw new Error(`the grid has no column "${id}"`)
  return column
}

/** The summary of the selected cell ranges of the grid (`rangeSummary` of the editing package). */
export const rangeSummaryOf = (table: GridEngineTable) =>
  rangeSummary(table as unknown as Parameters<typeof rangeSummary>[0])

/**
 * The table of a demo grid (`<DemoColumns>` and no `@features`), for a test that reads or writes
 * the table state. The table has the features of `makeTable`. It throws before the grid renders.
 */
export function demoTable(host: GridStateHandle): DemoTable {
  return renderedTable(host) as unknown as DemoTable
}

/**
 * The table of an item grid (`<ItemColumns>` and `@features={{rangeFeatures}}`), for a test that
 * reads the cell ranges. It throws before the grid renders.
 */
export function itemTable(host: GridStateHandle): ItemTable {
  return renderedTable(host) as unknown as ItemTable
}

/**
 * The table of a grid with the cell ranges (`@features={{rangeFeatures}}` of the editing
 * fixtures) and its own columns, for a test that selects a range. It throws before the grid
 * renders.
 */
export function rangeTable(host: GridStateHandle): Table<typeof rangeFeatures, object> {
  return renderedTable(host) as unknown as Table<typeof rangeFeatures, object>
}

/**
 * The table of an order grid (`<OrderColumns>` and `@features={{features}}` of the UI fixtures),
 * for a test that reads or writes the filters, the grouping or the column state. It throws before
 * the grid renders.
 */
export function orderTable(host: GridStateHandle): OrderTable {
  return renderedTable(host) as unknown as OrderTable
}

/**
 * The table of a grid with `@features={{features}}` of the UI fixtures and its own columns, for a
 * test that reads or writes the filters. `Row` is the row type of its `@data`. It throws before
 * the grid renders.
 */
export function featureTable<Row extends object>(
  host: GridStateHandle,
): Table<typeof features, Row> {
  return renderedTable(host) as unknown as Table<typeof features, Row>
}

/**
 * The table of a chart sales grid (`<SalesColumns>` and `@features={{features}}` of the chart
 * fixtures), for a test that writes the sort state. It throws before the grid renders.
 */
export function salesTable(host: GridStateHandle): SalesTable {
  return renderedTable(host) as unknown as SalesTable
}

/**
 * The table of a server grid (`<PersonColumns>` and `@features={{serverFeatures}}` of the data
 * fixtures), for a test that writes the sort or the filters. It throws before the grid renders.
 */
export function serverTable(host: GridStateHandle): ServerTable {
  return renderedTable(host) as unknown as ServerTable
}

/**
 * The table of a full grid (`<FullColumns>` and `@features={{fullFeatures}}` of the state
 * fixtures), for a test that reads the state slices. It throws before the grid renders.
 */
export function fullTable(host: GridStateHandle): FullTable {
  return renderedTable(host) as unknown as FullTable
}

/** The table of the grid of the handle. It throws before the grid renders. */
export function renderedTable(host: GridStateHandle): GridEngineTable {
  const table = host.table
  if (!table) throw new Error('the grid has not rendered')
  return table
}
