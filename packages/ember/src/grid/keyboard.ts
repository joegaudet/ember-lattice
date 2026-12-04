// The APG grid keys that move the active cell (docs/prd/2026-12-01-m2-grid-contract/index.html, section 3).

/** A cell position, as 1-based `aria-rowindex` and `aria-colindex`. */
export interface CellPosition {
  row: number
  col: number
}

export interface GridBounds {
  /** The first row that the keys can go to: the leaf header row. */
  firstRow: number
  /** The last row: the header rows plus the data rows. */
  lastRow: number
  colCount: number
  /** The number of data rows in view, for PageUp and PageDown. */
  pageRows: number
  rtl: boolean
}

interface Keys {
  key: string
  ctrlKey: boolean
  metaKey: boolean
}

const clamp = (value: number, min: number, max: number) => Math.min(Math.max(value, min), max)

/** The next active cell for a key, or null when the key does not move the active cell. */
export function moveCell(event: Keys, from: CellPosition, bounds: GridBounds): CellPosition | null {
  const { firstRow, lastRow, colCount, pageRows, rtl } = bounds
  const ctrl = event.ctrlKey || event.metaKey
  const to = (row: number, col: number): CellPosition => ({
    row: clamp(row, firstRow, lastRow),
    col: clamp(col, 1, colCount),
  })
  // In RTL, the inline start is on the right: Left and Right swap.
  const forward = rtl ? -1 : 1
  switch (event.key) {
    case 'ArrowUp':
      return to(from.row - 1, from.col)
    case 'ArrowDown':
      return to(from.row + 1, from.col)
    case 'ArrowLeft':
      return to(from.row, from.col - forward)
    case 'ArrowRight':
      return to(from.row, from.col + forward)
    case 'Home':
      return ctrl ? to(firstRow, 1) : to(from.row, 1)
    case 'End':
      return ctrl ? to(lastRow, colCount) : to(from.row, colCount)
    case 'PageUp':
      return to(from.row - Math.max(pageRows, 1), from.col)
    case 'PageDown':
      return to(from.row + Math.max(pageRows, 1), from.col)
    default:
      return null
  }
}
