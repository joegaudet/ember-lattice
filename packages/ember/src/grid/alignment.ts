// Aligned grids (contract section 11): grids with one `GridAlignment` share the horizontal
// scroll, and the column sizes, order and visibility of the column IDs that they share. A totals
// grid under a main grid is the usual case.

/** The column state that aligned grids share. */
export interface AlignedColumns {
  /** The size of each leaf column, by ID. */
  sizes: Readonly<Record<string, number>>
  /** The IDs of the visible leaf columns, in the order that the grid shows them. */
  order: ReadonlyArray<string>
  /** True for each visible leaf column, by ID. */
  visible: Readonly<Record<string, boolean>>
}

/** The part of `LatticeGrid` that an alignment uses. */
export interface AlignedGrid {
  alignedColumns(): AlignedColumns
  /** Makes the columns of this grid the same as `state`, for the IDs that both have. */
  alignColumns(state: AlignedColumns): void
  /** Sets the horizontal scroll offset, in CSS px. */
  alignScroll(left: number): void
}

export class GridAlignment {
  private grids = new Set<AlignedGrid>()

  /**
   * Adds a grid. A grid that joins takes the columns of the grids that are already there. The
   * returned function removes it.
   */
  join(grid: AlignedGrid): () => void {
    const first = [...this.grids][0]
    this.grids.add(grid)
    if (first) grid.alignColumns(first.alignedColumns())
    return () => this.grids.delete(grid)
  }

  /** A grid changed its columns: the other grids take the change. */
  columnsChanged(from: AlignedGrid): void {
    if (!this.grids.has(from)) return
    const state = from.alignedColumns()
    for (const grid of this.grids) if (grid !== from) grid.alignColumns(state)
  }

  /** A grid scrolled: the other grids scroll to the same offset. */
  scrolled(from: AlignedGrid, left: number): void {
    for (const grid of this.grids) if (grid !== from) grid.alignScroll(left)
  }
}
