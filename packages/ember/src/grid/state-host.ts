// The Grid keys of a saved view: the scroll offset and the active cell. This class has the
// shape of `GridStateHost` in `@ember-lattice/state` (ADR 0011), with no import of that package.
// Make it before the grid renders, give it to `persistGridState` and to `@stateHost`.

import type { GridEngineTable } from './types.ts'

export interface GridScrollOffset {
  top: number
  left: number
}

export interface GridCellRef {
  rowId: string
  columnId: string
}

export interface GridHostState {
  scroll?: GridScrollOffset
  activeCell?: GridCellRef | null
}

/** The part of `LatticeGrid` that the host uses. */
export interface GridStateTarget {
  /** The table of the grid: `@table`, or the table that the grid makes from `@data`. */
  readonly engineTable: GridEngineTable
  readState(): Required<GridHostState>
  applyState(state: GridHostState): void
  scrollToCell(rowId: string, columnId: string): boolean
  autoSizeColumns(columnIds?: ReadonlyArray<string>): void
  startEditing(rowId: string, columnId: string): boolean
}

/** The state of a grid that has not rendered, or that the user did not change. */
const INITIAL: Required<GridHostState> = { scroll: { top: 0, left: 0 }, activeCell: null }

export class GridStateHandle {
  private grid: GridStateTarget | null = null
  private pending: GridHostState = {}
  private listeners = new Set<() => void>()
  private tableListeners = new Set<(table: GridEngineTable) => void>()

  /**
   * The table of the grid, after the grid renders. Null before. With `@data`, the grid makes the
   * table, so actions and `persistGridState(host)` get it here (ADR 0028).
   */
  get table(): GridEngineTable | null {
    return this.grid?.engineTable ?? null
  }

  /**
   * Calls `listener` with the table when a grid attaches: after its first render, before the
   * first paint. With a grid that is attached, it calls it now. Returns a function that stops it.
   */
  onTable(listener: (table: GridEngineTable) => void): () => void {
    if (this.grid) listener(this.grid.engineTable)
    this.tableListeners.add(listener)
    return () => void this.tableListeners.delete(listener)
  }

  /** Before the grid renders, this is the state that waits for it. */
  read(): GridHostState {
    return this.grid ? this.grid.readState() : { ...INITIAL, ...this.pending }
  }

  /** Before the grid renders, the state waits; the grid applies it when it attaches. */
  apply(state: GridHostState): void {
    if (this.grid) this.grid.applyState(state)
    else this.pending = { ...this.pending, ...state }
  }

  /**
   * Makes a cell the active cell and scrolls it into view. The focus does not move. False: the
   * grid has not rendered, or it has no such row (with a row model: no loaded row) or column.
   */
  scrollToCell(rowId: string, columnId: string): boolean {
    return this.grid?.scrollToCell(rowId, columnId) ?? false
  }

  /**
   * Sizes the columns to their widest rendered content: all columns, or the given columns. A
   * column that is not rendered keeps its size. Before the grid renders, it does nothing.
   */
  autoSizeColumns(columnIds?: ReadonlyArray<string>): void {
    this.grid?.autoSizeColumns(columnIds)
  }

  /**
   * Opens the editor of a cell, as F2 does: the cell becomes the active cell, scrolls into view,
   * and the editor gets the focus. It works with any `editTrigger`, also `none`. False: the grid
   * has not rendered, has no `@editing`, or has no such loaded row or column, or the cell cannot
   * be edited.
   */
  startEditing(rowId: string, columnId: string): boolean {
    return this.grid?.startEditing(rowId, columnId) ?? false
  }

  subscribe(listener: () => void): () => void {
    this.listeners.add(listener)
    return () => this.listeners.delete(listener)
  }

  /** The grid calls this when it renders. The returned function detaches it. */
  attach(grid: GridStateTarget): () => void {
    this.grid = grid
    const pending = this.pending
    this.pending = {}
    if (Object.keys(pending).length > 0) grid.applyState(pending)
    for (const listener of this.tableListeners) listener(grid.engineTable)
    return () => {
      if (this.grid !== grid) return
      // A grid that renders again with this handle gets the last state back.
      this.pending = grid.readState()
      this.grid = null
    }
  }

  /** The grid calls this when its scroll offset or its active cell changes. */
  notify(): void {
    for (const listener of this.listeners) listener()
  }
}
