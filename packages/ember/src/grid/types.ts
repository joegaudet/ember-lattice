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
