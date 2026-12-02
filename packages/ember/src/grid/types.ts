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
  /** `popup`: the editor opens under the cell, not over it. Default: `cell`. */
  editMode?: 'cell' | 'popup'
  /** A component in the header cell, after the label: a column menu button, for example. */
  header?: ComponentLike<LatticeHeaderSignature>
}

/** The args of a header slot (`meta.lattice.header`) and of a floating filter (`@floatingFilter`). */
export interface LatticeHeaderSignature {
  Args: { column: GridColumn }
}

/** The find hook (`@find`): a `FindModel` from `@ember-lattice/ui` fits it. */
export interface GridFind {
  /** The value of `data-find-match` on the cell: `current`, `match` or none. */
  matchAt(rowId: string, columnId: string): 'current' | 'match' | undefined
}

/** The cell of a context menu request: a right click, Shift+F10 or the ContextMenu key. */
export interface GridContextTarget {
  row: GridRow
  column: GridColumn
  /** The point in the viewport where the menu opens. */
  x: number
  y: number
  /** True when a key opened the menu. */
  keyboard: boolean
}

/** What the `contextMenu` block of `LatticeGrid` gets. */
export interface GridContextMenuApi {
  /** The cell of the open request, or null. */
  target: GridContextTarget | null
  /** Tell the grid that the menu closed. */
  close: () => void
  /** The selected cells (or the active cell) as TSV, with the header labels first if asked. */
  copyText: (withHeaders?: boolean) => string
  /** Pastes TSV at the start of the selection, through `@editing`. */
  pasteText: (text: string) => Promise<void>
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
  // The cell selection feature of the engine: a mouse press starts or extends a range.
  getSelectionStartHandler?(contextDocument?: Document): (event: unknown) => void
  getSelectionExtendHandler?(): (event: unknown) => void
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
  // The cell selection feature of the engine (ranges of cells, M6).
  getCellSelectionBounds?(): ReadonlyArray<GridRange>
  getFocusedCell?(): unknown
  setFocusedCell?(rowId: string, columnId: string): void
  extendCellSelection?(direction: 'up' | 'down' | 'left' | 'right'): void
  selectAllCells?(): void
  selectCellRange?(
    range: {
      anchorRowId: string
      anchorColumnId: string
      focusRowId: string
      focusColumnId: string
    },
    options?: { mode?: 'replace' | 'include' | 'exclude' },
  ): void
}

/** A range of cells, as inclusive 0-based display indexes (the engine `CellSelectionBounds`). */
export interface GridRange {
  minRowIndex: number
  maxRowIndex: number
  minColumnIndex: number
  maxColumnIndex: number
}

/** One cell: its row and its column. */
export interface GridEditCell {
  row: GridRow
  column: GridColumn
}

/** The editor that the grid renders in `.lt-overlay` while a cell is in edit. */
export interface GridEditorSignature {
  Args: {
    cell: GridEditCell
    /** Put this on the focusable element of the editor. */
    id: string
    /** The accessible name of the editor: the column header. */
    label: string
    value: unknown
    onChange: (value: unknown) => void
    invalid: boolean
  }
}

/**
 * The editing plug-in of the grid (`@editing`). `@ember-lattice/editing` gives one
 * (`EditController`). The grid owns the keys, the focus, the overlay and the range geometry. The
 * plug-in owns the values: the edit machine, validation, the save, batch staging and undo.
 */
export interface GridEditing {
  /** The cell in edit, or null. */
  readonly active: GridEditCell | null
  /** The value in the editor. */
  readonly draft: unknown
  setDraft: (value: unknown) => void
  /** The state of the edit machine, for `data-lt-edit-state`. */
  readonly state: string
  /** The validation errors of the edit. */
  readonly errors: readonly string[]
  readonly Editor: ComponentLike<GridEditorSignature>
  canEdit(cell: GridEditCell): boolean
  /** Opens the editor. A `text` (a typed key) replaces the value. */
  begin(cell: GridEditCell, text?: string): void
  /** Validates and saves (or stages) the draft. False: the value is not valid. */
  commit(): Promise<boolean>
  cancel(): void
  undo(): Promise<void>
  redo(): Promise<void>
  /** A value that is staged or in a save, which the grid shows in place of the row value. */
  pendingValue(rowId: string, columnId: string): { value: unknown } | undefined
  /** True for a staged value of a batch edit (`data-dirty`). */
  isDirty(rowId: string, columnId: string): boolean
  /** Pastes TSV text. `cellAt(row, col)` gives the cell at an offset from the paste origin. */
  paste(text: string, cellAt: (row: number, col: number) => GridEditCell | undefined): Promise<void>
  /** Fills each line: the values of `source` extend into `target`, in order. */
  fill(lines: ReadonlyArray<{ source: GridEditCell[]; target: GridEditCell[] }>): Promise<void>
  /** Clears the cells (a cut). */
  clear(cells: GridEditCell[]): Promise<void>
  /** The last result to announce (a save, a failed save, a paste). The grid live region reads it. */
  readonly message?: string
  /** `row`: Enter opens an editor for each editable column of the row (full-row edit). */
  readonly mode?: 'cell' | 'row'
  /** The row in a full-row edit, or null. */
  readonly activeRow?: GridRow | null
  /** The values of a full-row edit, by column ID. */
  readonly rowDraft?: Readonly<Record<string, unknown>>
  setRowValue?: (columnId: string, value: unknown) => void
  /** Opens a full-row edit. The plug-in keeps the columns that it can edit. */
  beginRow?(row: GridRow, columns: ReadonlyArray<GridColumn>): void
  /** Validates all fields and saves them as one undo step. False: a value is not valid. */
  commitRow?(): Promise<boolean>
  readonly RowEditor?: ComponentLike<GridRowEditorSignature>
}

/** One field of a full-row edit. */
export interface GridRowEditorField {
  column: GridColumn
  /** The ID for the control of the field. */
  id: string
  /** The accessible name: the column header. */
  label: string
}

/** The row editor that the grid renders over the row in a full-row edit. */
export interface GridRowEditorSignature {
  Args: {
    row: GridRow
    fields: ReadonlyArray<GridRowEditorField>
    values: Readonly<Record<string, unknown>>
    onChange: (columnId: string, value: unknown) => void
  }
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
