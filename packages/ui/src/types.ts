// The parts of a Lattice table and column that the UI reads and writes. The UI uses these
// structural types, so it works with a table of any features and any row type.
import is from '@sindresorhus/is'
import type { CellData, RowData, TableFeatures } from '@ember-lattice/core'
import type { GridColumn } from '@ember-lattice/ember'

/** The filter UI of a column. */
export type FilterKind = 'text' | 'number' | 'date' | 'set'

/** The UI options of a column, in `columnDef.meta.latticeUi`. */
export interface LatticeUiColumnMeta {
  /** The filter UI and the value type of the column. Default: `text`. */
  filter?: FilterKind
}

declare module '@ember-lattice/core' {
  // The parameter list must be the same as in core. The `_` parameters are not used.
  interface ColumnMeta<
    in out _TFeatures extends TableFeatures,
    in out _TData extends RowData,
    _TValue extends CellData = CellData,
  > {
    latticeUi?: LatticeUiColumnMeta
  }
}

export interface UiColumn {
  id: string
  depth?: number
  columns: ReadonlyArray<UiColumn>
  columnDef: { header?: unknown; meta?: { latticeUi?: LatticeUiColumnMeta } }
  getFilterValue?(): unknown
  setFilterValue?(value: unknown): void
  getIsFiltered?(): boolean
  getFacetedUniqueValues?(): Map<unknown, number>
  getCanSort?(): boolean
  getIsSorted?(): false | 'asc' | 'desc'
  toggleSorting?(desc?: boolean, multi?: boolean): void
  clearSorting?(): void
  getCanPin?(): boolean
  getIsPinned?(): false | 'start' | 'end'
  pin?(position: false | 'start' | 'end'): void
  getCanHide?(): boolean
  getIsVisible?(): boolean
  toggleVisibility?(value?: boolean): void
  getCanGroup?(): boolean
  getIsGrouped?(): boolean
  toggleGrouping?(): void
}

export interface UiRow {
  id: string
  getValue(columnId: string): unknown
  getIsSelected?(): boolean
}

export interface UiRowModel {
  rows: ReadonlyArray<UiRow>
  flatRows?: ReadonlyArray<UiRow>
}

export interface UiTable {
  getAllColumns(): ReadonlyArray<UiColumn>
  getAllLeafColumns(): ReadonlyArray<UiColumn>
  getColumn?(id: string): UiColumn | undefined
  getRowModel(): UiRowModel
  getCoreRowModel?(): UiRowModel
  getFilteredRowModel?(): UiRowModel
  getSelectedRowModel?(): UiRowModel
  setGlobalFilter?(value: unknown): void
  setColumnOrder?(order: string[]): void
  setGrouping?(grouping: string[]): void
  atoms: {
    globalFilter?: { get(): unknown }
    columnOrder?: { get(): string[] }
    grouping?: { get(): string[] }
    columnFilters?: { get(): Array<{ id: string; value: unknown }> }
    rowSelection?: { get(): Record<string, boolean> }
  }
}

/** The header text of a column: its `header` when it is a string, else its ID. */
export const headerText = (column: UiColumn): string =>
  is.string(column.columnDef.header) ? column.columnDef.header : column.id

/** The filter kind of a column. */
export const filterKind = (column: UiColumn): FilterKind =>
  column.columnDef.meta?.latticeUi?.filter ?? 'text'

const isUiColumn = (column: GridColumn): column is GridColumn & UiColumn =>
  'columns' in column && is.array(column.columns)

/** The column of a Grid slot as a UI column: an engine column has all of it. */
export const asUiColumn = (column: GridColumn): UiColumn | undefined =>
  isUiColumn(column) ? column : undefined
