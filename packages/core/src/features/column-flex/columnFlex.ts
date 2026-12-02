// Lattice: flex widths and auto-size (ADR 0019). Not ported.
import type { ColumnSizingState } from '../column-sizing/columnSizingFeature.types.ts'

/** One flex column for `flexWidths`. */
export interface FlexColumn {
  id: string
  flex: number
  minSize: number
  maxSize: number
}

/**
 * Splits `freeWidth` among flex columns by their `flex` share. A share below `minSize` or above
 * `maxSize` is clamped, and the other columns split the rest again. The sizes are whole pixels:
 * the largest fractions get the remainder, so the sizes add up to the free width when no clamp
 * applies.
 */
export function flexWidths(columns: readonly FlexColumn[], freeWidth: number): ColumnSizingState {
  const sizes: ColumnSizingState = {}
  let open = columns.filter(c => c.flex > 0)
  let free = freeWidth
  for (;;) {
    const total = open.reduce((s, c) => s + c.flex, 0)
    const clamped = open.filter(c => {
      const share = (free * c.flex) / total
      return share < c.minSize || share > c.maxSize
    })
    if (clamped.length === 0) break
    for (const c of clamped) {
      const share = (free * c.flex) / total
      sizes[c.id] = share < c.minSize ? c.minSize : c.maxSize
    }
    for (const c of clamped) free -= sizes[c.id]!
    open = open.filter(c => !clamped.includes(c))
  }
  const total = open.reduce((s, c) => s + c.flex, 0)
  const exact = open.map(c => ({ id: c.id, share: (Math.max(0, free) * c.flex) / total }))
  let rest = Math.round(exact.reduce((s, e) => s + e.share - Math.floor(e.share), 0))
  for (const e of [...exact].sort((a, b) => (b.share % 1) - (a.share % 1))) {
    sizes[e.id] = Math.floor(e.share) + (rest-- > 0 ? 1 : 0)
  }
  return sizes
}

/** The part of an engine column that flex and auto-size read. */
interface SizedColumn {
  id: string
  columnDef: { flex?: number; minSize?: number; maxSize?: number }
  getSize(): number
}

/** The part of an engine table that flex and auto-size read and write. */
interface SizingTable {
  getAllLeafColumns(): readonly SizedColumn[]
  getVisibleLeafColumns?(): readonly SizedColumn[]
  setColumnSizing(updater: (old: ColumnSizingState) => ColumnSizingState): void
}

const bounds = (c: SizedColumn) => ({
  minSize: c.columnDef.minSize ?? 20,
  maxSize: c.columnDef.maxSize ?? Number.MAX_SAFE_INTEGER,
})

/**
 * Sets the size of each visible column with `flex` from the available width: the width less the
 * sizes of the visible columns with no `flex`. Call it again when the width changes. It returns
 * the new sizes.
 */
export function applyFlexWidths(table: SizingTable, availableWidth: number): ColumnSizingState {
  const visible = table.getVisibleLeafColumns?.() ?? table.getAllLeafColumns()
  let fixed = 0
  const flex: FlexColumn[] = []
  for (const c of visible) {
    if ((c.columnDef.flex ?? 0) > 0) flex.push({ id: c.id, flex: c.columnDef.flex!, ...bounds(c) })
    else fixed += c.getSize()
  }
  const sizes = flexWidths(flex, availableWidth - fixed)
  table.setColumnSizing(old => ({ ...old, ...sizes }))
  return sizes
}

/**
 * Sets column sizes from measured content widths. The grid measures; `measure` gives the width
 * of a column's widest content, or `undefined` to keep its size. The size is rounded up and kept
 * between `minSize` and `maxSize`. With no `columnIds`, it sizes every leaf column.
 */
export function autoSizeColumns<TColumn extends SizedColumn>(
  table: Pick<SizingTable, 'setColumnSizing'> & { getAllLeafColumns(): readonly TColumn[] },
  measure: (column: TColumn) => number | undefined,
  columnIds?: readonly string[],
): ColumnSizingState {
  const sizes: ColumnSizingState = {}
  for (const c of table.getAllLeafColumns()) {
    if (columnIds && !columnIds.includes(c.id)) continue
    const width = measure(c)
    if (width === undefined || Number.isNaN(width)) continue
    const { minSize, maxSize } = bounds(c)
    sizes[c.id] = Math.min(maxSize, Math.max(minSize, Math.ceil(width)))
  }
  table.setColumnSizing(old => ({ ...old, ...sizes }))
  return sizes
}
