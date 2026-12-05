// Tables for the `LatticeGrid` tests and the demo. The values come from the row index and the
// column index, so a table of 1M rows and 200 columns keeps no value array.
import {
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef, ColumnPinningState, TableState } from '@ember-lattice/core'
import type { LatticeColumnMeta } from '@ember-lattice/ember'

export const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

/** A data row: only its index. Each value is computed from it. */
export interface DemoRow {
  index: number
}

export type DemoColumnDef = ColumnDef<typeof features, DemoRow>

/** The value of a cell: the first column is a number, so a sort reverses it in a clear way. */
export const valueAt = (row: number, col: number): string | number =>
  col === 0 ? row : `${row}:${col}`

export interface TableSpec {
  rowCount: number
  colCount: number
  colWidth?: number
  pinning?: ColumnPinningState
  /** Column options by column index, merged into `meta.lattice`. */
  lattice?: Record<number, LatticeColumnMeta>
  /** Column defs to put before the data columns (a selection column, for example). */
  before?: Array<DemoColumnDef>
  /** Column groups: each group has a header and a number of columns. */
  groups?: Array<{ header: string; size: number }>
  initialState?: Partial<TableState<typeof features>>
}

export const columnId = (col: number) => `c${col}`

// The template form (ADR 0028) -----------------------------------------------------------------

/** The data rows of a demo grid, for `@data`: each row has only its index. */
export const demoRows = (rowCount: number): DemoRow[] =>
  Array.from({ length: rowCount }, (_, index) => ({ index }))

/** The ID of a demo row, for `@getRowId`: `r` and the index, as `makeTable` gives it. */
export const demoRowId = (row: DemoRow) => `r${row.index}`

/** The value of a demo row in the column `col`, for `@value={{valueIn 1}}`. */
export const valueIn = (col: number) => (row: DemoRow) => valueAt(row.index, col)

/** The args of the `<g.Column>` of one demo column. */
export interface DemoColumn {
  id: string
  label: string
  value: (row: DemoRow) => string | number
}

/** The demo columns from `Column from` to `Column to - 1`, for `{{#each}}` over `<g.Column>`. */
export const demoColumns = (to: number, from = 0): DemoColumn[] =>
  Array.from({ length: to - from }, (_, i) => {
    const col = from + i
    return {
      id: columnId(col),
      label: `Column ${col}`,
      value: valueIn(col),
    }
  })

// The engine form --------------------------------------------------------------------------------

export function makeColumns(spec: TableSpec): Array<DemoColumnDef> {
  const leaves = demoColumns(spec.colCount).map((column, col): DemoColumnDef => ({
    id: column.id,
    header: column.label,
    accessorFn: column.value,
    size: spec.colWidth ?? 100,
    sortFn: 'basic',
    meta: spec.lattice?.[col] ? { lattice: spec.lattice[col] } : undefined,
  }))
  const before = spec.before ?? []
  if (!spec.groups) return [...before, ...leaves]
  let at = 0
  const grouped = spec.groups.map((group, g): DemoColumnDef => ({
    id: `g${g}`,
    header: group.header,
    columns: leaves.slice(at, (at += group.size)),
  }))
  return [...before, ...grouped, ...leaves.slice(at)]
}

export function makeTable(spec: TableSpec) {
  const data = Array.from({ length: spec.rowCount }, (_, index): DemoRow => ({ index }))
  return constructTable({
    features,
    columns: makeColumns(spec),
    data,
    getRowId: (row: DemoRow) => `r${row.index}`,
    initialState: {
      ...(spec.pinning && { columnPinning: spec.pinning }),
      ...spec.initialState,
    },
  })
}

export type DemoTable = ReturnType<typeof makeTable>
