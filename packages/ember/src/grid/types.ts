// The parts of a `@ember-lattice/core` table that `LatticeGrid` reads. These are structural
// types: a table with any feature set fits, and a member of a feature that the table does not
// have is optional. The grid checks for each optional member before it uses the feature.
import type { ComponentLike } from '@glint/template'
import type { CellData, RowData, TableFeatures } from '@ember-lattice/core'
import type { CellState } from './cell-state.ts'

/** The column options of `LatticeGrid`, in `columnDef.meta.lattice`. */
export interface LatticeColumnMeta {
  /** A full cell component. */
  cell?: ComponentLike<LatticeCellSignature>
  /** `'cheap'` cells reuse row slots. `'full'` cells are keyed by row ID (ADR 0002). */
  cellKind?: 'cheap' | 'full'
  /** The text of a cheap cell. Default: `String(value ?? '')`. */
  format?: (value: unknown) => string
  /** The text alignment, in logical directions. */
  align?: 'start' | 'end' | 'center'
}

declare module '@ember-lattice/core' {
  // The parameter list must be the same as in core. The `_` parameters are not used.
  interface ColumnMeta<
    in out _TFeatures extends TableFeatures,
    in out _TData extends RowData,
    _TValue extends CellData = CellData,
  > {
    lattice?: LatticeColumnMeta
  }
}

export type PinSide = false | 'start' | 'end'

export interface GridColumn {
  id: string
  columnDef: { header?: unknown; meta?: { lattice?: LatticeColumnMeta } }
  getSize?(): number
  getStart?(position?: PinSide | 'center'): number
  getAfter?(position?: PinSide | 'center'): number
  getIsPinned?(): PinSide
  getCanSort?(): boolean
  getIsSorted?(): false | 'asc' | 'desc'
  getToggleSortingHandler?(): undefined | ((event: unknown) => void)
  getCanResize?(): boolean
}

export interface GridHeader {
  id: string
  colSpan: number
  isPlaceholder: boolean
  column: GridColumn
  getContext(): object
  getLeafHeaders(): ReadonlyArray<GridHeader>
}

export interface GridHeaderGroup {
  id: string
  depth: number
  headers: ReadonlyArray<GridHeader>
}

export interface GridCell {
  id: string
  getValue(): unknown
}

export interface GridRow {
  id: string
  index: number
  original: unknown
  getValue(columnId: string): unknown
  getAllCellsByColumnId(): Record<string, GridCell>
  getCanSelect?(): boolean
  getCanMultiSelect?(): boolean
  getIsSelected?(): boolean
  toggleSelected?(value?: boolean): void
}

type Updater<T> = T | ((old: T) => T)

/** The table that `LatticeGrid` reads. A table from `constructTable` fits this type. */
export interface GridTable {
  getHeaderGroups(): ReadonlyArray<GridHeaderGroup>
  getRowModel(): { rows: ReadonlyArray<GridRow> }
  getAllLeafColumns(): ReadonlyArray<GridColumn>
  getVisibleLeafColumns?(): ReadonlyArray<GridColumn>
  getStartVisibleLeafColumns?(): ReadonlyArray<GridColumn>
  getCenterVisibleLeafColumns?(): ReadonlyArray<GridColumn>
  getEndVisibleLeafColumns?(): ReadonlyArray<GridColumn>
  setColumnSizing?(updater: Updater<Record<string, number>>): void
  setColumnOrder?(updater: Updater<Array<string>>): void
  toggleAllRowsSelected?(value?: boolean): void
  getIsAllRowsSelected?(): boolean
}

/** The arguments of a full cell component. */
export interface LatticeCellSignature {
  Args: {
    cell: GridCell
    row: GridRow
    column: GridColumn
    value: unknown
    state: CellState
  }
}

/** A group row of a server row model. */
export interface GridGroupInfo {
  /** The 1-based level (`aria-level`). */
  level: number
  expanded: boolean
  /** The text of the group cell, for example `red (12)`. */
  label: string
}

/**
 * A row model from `@ember-lattice/data` (or any object of this shape). With `@rowModel`, the
 * grid shows the rows of the model, not `table.getRowModel()`. A row that is not loaded is a
 * skeleton row.
 */
export interface GridRowModel {
  /** The number of rows, or null when it is not known (`aria-rowcount="-1"`). */
  readonly rowCount: number | null
  /** The number of rows the grid shows: loaded rows and skeleton rows. */
  readonly displayCount: number
  /** The row at a display index, or undefined when it is not loaded. */
  rowAt(index: number): GridRow | undefined
  /** True when the load of the row failed. */
  failedAt?(index: number): boolean
  /** The grid calls this after a render with the rows in view (`end` is exclusive). */
  setRange(start: number, end: number): void
  /** A value that changes with the query (sort, filter, group). */
  readonly queryKey?: string
  /** True when rows have levels: the grid is a treegrid. */
  readonly tree?: boolean
  /** The 1-based level of a row. */
  levelAt?(index: number): number
  groupAt?(index: number): GridGroupInfo | undefined
  toggleGroup?(index: number): void
  /** The grand total: a row pinned to the bottom of the grid, after the last row. */
  readonly totalRow?: GridRow
}
