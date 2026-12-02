// LatticeGrid: the Grid surface (docs/m2-grid-contract.md). Rows recycle in slots, full cells
// are keyed by row ID, and the active row is held (ADR 0002). Pinned cells are sticky in one
// scroll container (ADR 0004). Above the element height cap, the rows scroll scaled (ADR 0003).
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { warn } from '@ember/debug'
import { fn } from '@ember/helper'
import { on } from '@ember/modifier'
import { renderSettled } from '@ember/renderer'
import { waitForPromise } from '@ember/test-waiters'
import { htmlSafe } from '@ember/template'
import type { SafeString } from '@ember/template'
import { modifier } from 'ember-modifier'
import is from '@sindresorhus/is'
import {
  ScaledScroll,
  VirtualScroll,
  VirtualizerState,
  bindScaledInput,
  sizerSize,
} from '@ember-lattice/virtual'
import type { ComponentLike } from '@glint/template'
import { CellStateStore } from './cell-state.ts'
import { moveCell } from './keyboard.ts'
import { GridStateHandle } from './state-host.ts'
import type { GridHostState, GridStateTarget } from './state-host.ts'
import type { CellPosition } from './keyboard.ts'
import type {
  GridCell,
  GridColumn,
  GridGroupInfo,
  GridHeader,
  GridRow,
  GridRowModel,
  GridTable,
  LatticeCellSignature,
  PinSide,
} from './types.ts'

export interface LatticeGridSignature {
  Element: HTMLDivElement
  Args: {
    /** A table from `@ember-lattice/core` `constructTable`. */
    table: GridTable
    /** The accessible name of the grid. */
    label: string
    /** The fixed row height in px. Default: 32. */
    rowHeight?: number
    /** The number of rows outside the view on each side. Default: 4. */
    overscan?: number
    /** The ID of a row. Default: the table row ID. */
    getRowId?: (row: GridRow) => string
    /** Called on Enter or a double click on a data cell. */
    onCellActivate?: (target: { row: GridRow; column: GridColumn }) => void
    /** A row model from `@ember-lattice/data`. Default: the rows of the table. */
    rowModel?: GridRowModel
    /**
     * The handle that saves and restores the scroll offset and the active cell, from
     * `LatticeGrid.stateHost()`. Give the same handle to `persistGridState` as `host`.
     */
    stateHost?: GridStateHandle
  }
}

const DEFAULT_ROW_HEIGHT = 32
const DEFAULT_OVERSCAN = 4
const DEFAULT_COLUMN_SIZE = 150
const MIN_COLUMN_SIZE = 20
const MAX_COLUMN_SIZE = 2000
const RESIZE_STEP = 10
/** A header must move this far, in px, before a press becomes a reorder drag. */
const DRAG_THRESHOLD = 4
/** Above this row count, a full cell column gets a dev-mode warning (ADR 0002 cost). */
const FULL_CELL_ROW_LIMIT = 100_000

/**
 * One leaf column in a row. The list has all columns in their order, so a change of the column
 * range never moves a cell element: it only adds or removes cells (focus stays on the cell).
 */
interface ColumnSlot {
  key: string
  column: GridColumn
  /** False for a center column outside the range: it has no element. */
  rendered: boolean
  /** A spacer before the cell, for the center columns before it that are not rendered. */
  gap: SafeString | null
  /** The 1-based `aria-colindex`. */
  aria: number
  pin: PinSide
  size: number
  style: SafeString
  component: ComponentLike<LatticeCellSignature> | null
  full: boolean
}

/** The cells of a row and the spacer after the center range when no column is end-pinned. */
interface RowLayout {
  slots: ColumnSlot[]
  tail: SafeString | null
}

/** A header cell in a group row. */
interface GroupSlot {
  key: string
  header: GridHeader
  label: string
  aria: number
  colSpan: number
  pin: PinSide
  style: SafeString
}

/** A data row in a slot or in the held layer. */
interface RowView {
  row: GridRow
  id: string
  /** The 0-based index in the row model. */
  index: number
  /** True for the active row: it stays rendered also outside the range. */
  held: boolean
  style: SafeString
  /** The 1-based `aria-level` in a treegrid. */
  level: number | undefined
  group: GridGroupInfo | undefined
}

/** A row that is not loaded: skeleton cells, `aria-busy`, or `data-failed`. */
interface SkeletonView {
  row: undefined
  id: string
  index: number
  held: boolean
  failed: boolean
  style: SafeString
  level: number | undefined
}

const asRowView = (view: RowView | SkeletonView): RowView | undefined =>
  view.row ? (view as RowView) : undefined

const asSkeleton = (view: RowView | SkeletonView): SkeletonView | undefined =>
  view.row ? undefined : (view as SkeletonView)

const expandedOf = (group: GridGroupInfo | undefined) =>
  group ? (group.expanded ? 'true' : 'false') : undefined

const px = (n: number) => `${n}px`
const sizeOf = (column: GridColumn) => column.getSize?.() ?? DEFAULT_COLUMN_SIZE
const clamp = (value: number, min: number, max: number) => Math.min(Math.max(value, min), max)
const textOf = (value: unknown) => (is.string(value) ? value : null)

/** The header text: the string `header` of the column def, or its result, or the column ID. */
function headerLabel(header: GridHeader): string {
  const def = header.column.columnDef.header
  if (is.function(def)) {
    const result: unknown = Reflect.apply(def, undefined, [header.getContext()])
    return textOf(result) ?? header.column.id
  }
  return textOf(def) ?? header.column.id
}

const columnStyle = (size: number, pin: PinSide, inset: number, align?: string) =>
  htmlSafe(
    `inline-size: ${px(size)}` +
      (pin ? `; inset-inline-${pin}: ${px(inset)}` : '') +
      (align ? `; text-align: ${align}` : ''),
  )

const sortOf = (column: GridColumn) => {
  if (!column.getCanSort?.()) return undefined
  const sorted = column.getIsSorted?.()
  return sorted === 'asc' ? 'ascending' : sorted === 'desc' ? 'descending' : 'none'
}

const cellOf = (row: GridRow, column: GridColumn): GridCell => {
  const cell = row.getAllCellsByColumnId()[column.id]
  if (!cell) throw new Error(`LatticeGrid: row ${row.id} has no cell for column ${column.id}`)
  return cell
}

/** A one-item list, so `{{#each}}` keys a full cell by its row ID. */
const keyed = (id: string) => [id]

const cellText = (row: GridRow, column: GridColumn) => {
  const value = row.getValue(column.id)
  const format = column.columnDef.meta?.lattice?.format
  if (format) return format(value)
  // A value that is not a primitive needs a `format` to show as text. NaN shows as no text.
  if (is.string(value)) return value
  if (is.number(value) || is.boolean(value) || is.bigint(value)) return String(value)
  return ''
}

/** The first cell of the total row says "Total" when its column has no total. */
const totalText = (row: GridRow, slot: ColumnSlot) => {
  const text = cellText(row, slot.column)
  return text === '' && slot.aria === 1 ? 'Total' : text
}

const selectedOf = (row: GridRow) => {
  if (!row.getIsSelected) return undefined
  return row.getIsSelected() ? 'true' : 'false'
}

const isPinned = (pin: PinSide) => (pin ? pin : undefined)

/** A full cell is keyed by row ID (ADR 0002): a new component for each new row. */
const isFull = (column: GridColumn) => {
  const lattice = column.columnDef.meta?.lattice
  return lattice?.cell !== undefined && lattice.cellKind !== 'cheap'
}

/** The fields of a center column outside the range. */
const HIDDEN = {
  rendered: false,
  gap: null,
  pin: false,
  style: htmlSafe(''),
  component: null,
  full: false,
} as const

/**
 * The assignment of rows to slots. A row keeps its slot while it is wanted. A new row takes a
 * free slot. This is a cache of the last render, not tracked state.
 */
class SlotPool {
  private _size = 0
  private _assigned = new Map<number, number>()

  /** The row index in each slot, or null for an empty slot. */
  assign(indexes: ReadonlyArray<number>): Array<number | null> {
    // shortcut: the pool only grows; a smaller range leaves empty slots, not fewer elements.
    this._size = Math.max(this._size, indexes.length)
    const next = new Map<number, number>()
    const used = new Set<number>()
    for (const index of indexes) {
      const slot = this._assigned.get(index)
      if (slot !== undefined) {
        next.set(index, slot)
        used.add(slot)
      }
    }
    let free = 0
    for (const index of indexes) {
      if (next.has(index)) continue
      while (used.has(free)) free++
      next.set(index, free)
      used.add(free)
    }
    this._assigned = next
    const slots: Array<number | null> = Array.from({ length: this._size }, () => null)
    for (const [index, slot] of next) slots[slot] = index
    return slots
  }
}

class LatticeRow extends Component<{
  Args: { grid: LatticeGrid; view: RowView; slot: number }
}> {
  get ariaRow() {
    return this.args.grid.headerRowCount + this.args.view.index + 1
  }

  /** The first cell of a group row holds the toggle and the group label. */
  groupCell = (aria: number) => this.args.view.group !== undefined && aria === 1

  toggle = () => this.args.grid.toggleGroup(this.args.view.index)

  <template>
    <div
      class='lt-row'
      role='row'
      aria-rowindex={{this.ariaRow}}
      aria-selected={{selectedOf @view.row}}
      aria-level={{@view.level}}
      aria-expanded={{expandedOf @view.group}}
      data-row-id={{@view.id}}
      data-slot={{@slot}}
      data-held={{if @view.held ''}}
      style={{@view.style}}
    >
      {{#each @grid.layout.slots key='key' as |slot|}}
        {{#if slot.rendered}}
          {{#if slot.gap}}
            <div class='lt-spacer' aria-hidden='true' style={{slot.gap}}></div>
          {{/if}}
          <div
            class='lt-cell'
            role='gridcell'
            aria-colindex={{slot.aria}}
            data-column-id={{slot.column.id}}
            data-pinned={{isPinned slot.pin}}
            tabindex={{@grid.tabIndexFor this.ariaRow slot.aria}}
            style={{slot.style}}
          >
            {{#if (this.groupCell slot.aria)}}
              <button
                type='button'
                class='lt-group-toggle'
                tabindex='-1'
                aria-label={{if @view.group.expanded 'Collapse' 'Expand'}}
                {{on 'click' this.toggle}}
              ></button>
              <span class='lt-group-label'>{{@view.group.label}}</span>
            {{else if slot.component}}
              {{#if slot.full}}
                {{#each (keyed @view.id) key='@identity'}}
                  <slot.component
                    @cell={{cellOf @view.row slot.column}}
                    @row={{@view.row}}
                    @column={{slot.column}}
                    @value={{@grid.valueFor @view.row slot.column}}
                    @state={{@grid.stateFor @view.id slot.column}}
                  />
                {{/each}}
              {{else}}
                <slot.component
                  @cell={{cellOf @view.row slot.column}}
                  @row={{@view.row}}
                  @column={{slot.column}}
                  @value={{@grid.valueFor @view.row slot.column}}
                  @state={{@grid.stateFor @view.id slot.column}}
                />
              {{/if}}
            {{else}}
              {{cellText @view.row slot.column}}
            {{/if}}
          </div>
        {{/if}}
      {{/each}}
      {{#if @grid.layout.tail}}
        <div class='lt-spacer' aria-hidden='true' style={{@grid.layout.tail}}></div>
      {{/if}}
    </div>
  </template>
}

/** A row that is not loaded yet: empty cells with `data-loading`, so the theme can style them. */
class SkeletonRow extends Component<{
  Args: { grid: LatticeGrid; view: SkeletonView; slot: number }
}> {
  get ariaRow() {
    return this.args.grid.headerRowCount + this.args.view.index + 1
  }

  <template>
    <div
      class='lt-row'
      role='row'
      aria-rowindex={{this.ariaRow}}
      aria-busy={{if @view.failed undefined 'true'}}
      aria-level={{@view.level}}
      data-failed={{if @view.failed ''}}
      data-slot={{@slot}}
      data-held={{if @view.held ''}}
      style={{@view.style}}
    >
      {{#each @grid.layout.slots key='key' as |slot|}}
        {{#if slot.rendered}}
          {{#if slot.gap}}
            <div class='lt-spacer' aria-hidden='true' style={{slot.gap}}></div>
          {{/if}}
          <div
            class='lt-cell'
            role='gridcell'
            aria-colindex={{slot.aria}}
            data-column-id={{slot.column.id}}
            data-pinned={{isPinned slot.pin}}
            data-loading
            tabindex={{@grid.tabIndexFor this.ariaRow slot.aria}}
            style={{slot.style}}
          ></div>
        {{/if}}
      {{/each}}
      {{#if @grid.layout.tail}}
        <div class='lt-spacer' aria-hidden='true' style={{@grid.layout.tail}}></div>
      {{/if}}
    </div>
  </template>
}

export default class LatticeGrid
  extends Component<LatticeGridSignature>
  implements GridStateTarget
{
  /** A new `GridStateHost` for `persistGridState` and `@stateHost` (ADR 0011). */
  static stateHost = () => new GridStateHandle()

  cellState = new CellStateStore()
  scale = new ScaledScroll({ totalSize: 0, viewportSize: 0 })

  /** The active cell, as `aria-rowindex` and `aria-colindex`. Null: the first data cell. */
  @tracked private _activeCell: CellPosition | null = null
  /** The text direction of the grid, read after it renders. Undefined before that. */
  @tracked dir: 'ltr' | 'rtl' | undefined = undefined

  get rtl() {
    return this.dir === 'rtl'
  }

  private get _active() {
    return this._activeCell
  }

  private set _active(position: CellPosition | null) {
    this._activeCell = position
    this.args.stateHost?.notify()
  }

  private pool = new SlotPool()
  private _element: HTMLElement | null = null
  private _scroller: HTMLElement | null = null
  private _suppressClick = false

  rowState = new VirtualizerState({
    count: this.rowCount,
    estimateSize: () => this.rowHeight,
    overscan: this.args.overscan ?? DEFAULT_OVERSCAN,
    paddingStart: this.headerHeight,
    scrollPaddingStart: this.headerHeight,
    scrollScale: this.scale,
  })

  colState = new VirtualizerState({
    horizontal: true,
    count: 0,
    estimateSize: () => DEFAULT_COLUMN_SIZE,
    overscan: 1,
  })

  /** The computed `--lt-row-height`, for the density presets when `@rowHeight` is not given. */
  @tracked private _cssRowHeight: number | null = null

  get rowHeight() {
    return this.args.rowHeight ?? this._cssRowHeight ?? DEFAULT_ROW_HEIGHT
  }

  private readRowHeight(grid: HTMLElement) {
    if (this.args.rowHeight !== undefined) return
    const value = parseFloat(getComputedStyle(grid).getPropertyValue('--lt-row-height'))
    const next = Number.isFinite(value) && value > 0 ? value : null
    if (next !== this._cssRowHeight) this._cssRowHeight = next
  }

  @cached get rows(): ReadonlyArray<GridRow> {
    return this.args.rowModel ? [] : this.args.table.getRowModel().rows
  }

  /** The number of body rows: the rows of the row model, or of the table. */
  get rowCount(): number {
    return this.args.rowModel?.displayCount ?? this.rows.length
  }

  /** The row at a 0-based index, or undefined when it is not loaded. */
  rowAt(index: number): GridRow | undefined {
    const model = this.args.rowModel
    return model ? model.rowAt(index) : this.rows[index]
  }

  toggleGroup = (index: number) => this.args.rowModel?.toggleGroup?.(index)

  @cached get headerGroups() {
    return this.args.table.getHeaderGroups()
  }

  get headerRowCount() {
    return Math.max(this.headerGroups.length, 1)
  }

  get headerHeight() {
    return this.headerRowCount * this.rowHeight
  }

  @cached get columns() {
    const table = this.args.table
    const start = table.getStartVisibleLeafColumns?.() ?? []
    const end = table.getEndVisibleLeafColumns?.() ?? []
    const center =
      table.getCenterVisibleLeafColumns?.() ??
      table.getVisibleLeafColumns?.() ??
      table.getAllLeafColumns()
    const width = (list: ReadonlyArray<GridColumn>) => list.reduce((n, c) => n + sizeOf(c), 0)
    const centerSizes = center.map(sizeOf)
    const centerStarts: number[] = []
    let at = 0
    for (const size of centerSizes) {
      centerStarts.push(at)
      at += size
    }
    return {
      start,
      center,
      end,
      all: [...start, ...center, ...end],
      centerSizes,
      centerStarts,
      startWidth: width(start),
      centerWidth: at,
      endWidth: width(end),
    }
  }

  get totalWidth() {
    const { startWidth, centerWidth, endWidth } = this.columns
    return startWidth + centerWidth + endWidth
  }

  get colCount() {
    return this.columns.all.length
  }

  /** The active cell, kept inside the grid when rows or columns go away. */
  get activeCell(): CellPosition {
    const firstData = this.headerRowCount + 1
    const lastRow = this.headerRowCount + this.rowCount
    const active = this._active ?? { row: Math.min(firstData, lastRow), col: 1 }
    return {
      row: clamp(active.row, this.headerRowCount, lastRow),
      col: clamp(active.col, 1, Math.max(this.colCount, 1)),
    }
  }

  /** The 0-based data row of the active cell, or -1 when it is a header cell. */
  get activeIndex() {
    return this.activeCell.row - this.headerRowCount - 1
  }

  tabIndexFor = (ariaRow: number, ariaCol: number) => {
    const active = this.activeCell
    return active.row === ariaRow && active.col === ariaCol ? 0 : -1
  }

  rowIdOf = (row: GridRow) => this.args.getRowId?.(row) ?? row.id

  valueFor = (row: GridRow, column: GridColumn) => row.getValue(column.id)

  stateFor = (rowId: string, column: GridColumn) => this.cellState.for(rowId, column.id)

  contains = (element: Element) => this._element?.contains(element) ?? false

  /** The cells of one row, in visual order: start-pinned, the center range, end-pinned. */
  @cached get layout(): RowLayout {
    const { start, center, end, centerSizes, centerStarts, centerWidth } = this.columns
    const slots: ColumnSlot[] = []
    const spacer = (size: number) => (size > 0 ? htmlSafe(`inline-size: ${px(size)}`) : null)
    const cell = (
      column: GridColumn,
      aria: number,
      pin: PinSide,
      inset: number,
      gap: SafeString | null = null,
    ): ColumnSlot => {
      const lattice = column.columnDef.meta?.lattice
      const component = lattice?.cell ?? null
      const size = sizeOf(column)
      return {
        key: column.id,
        column,
        rendered: true,
        gap,
        aria,
        pin,
        size,
        style: columnStyle(size, pin, inset, lattice?.align),
        component,
        full: isFull(column),
      }
    }

    let inset = 0
    start.forEach((column, i) => {
      slots.push(cell(column, i + 1, 'start', inset))
      inset += sizeOf(column)
    })

    // The center range, and the active column, so the one tab stop stays in the DOM.
    const indexes = new Set(this.colState.virtualItems.map(item => item.index))
    const activeCenter = this.activeCell.col - start.length - 1
    if (activeCenter >= 0 && activeCenter < center.length) indexes.add(activeCenter)
    let at = 0
    center.forEach((column, i) => {
      const aria = start.length + i + 1
      if (!indexes.has(i)) {
        slots.push({ ...HIDDEN, key: column.id, column, aria, size: centerSizes[i] ?? 0 })
        return
      }
      const begin = centerStarts[i] ?? 0
      slots.push(cell(column, aria, false, 0, spacer(begin - at)))
      at = begin + (centerSizes[i] ?? 0)
    })
    let rest = spacer(centerWidth - at)

    let after = end.reduce((n, c) => n + sizeOf(c), 0)
    end.forEach((column, i) => {
      after -= sizeOf(column)
      slots.push(cell(column, start.length + center.length + i + 1, 'end', after, rest))
      rest = null
    })
    return { slots, tail: rest }
  }

  /** The leaf header cells, in the same layout as the rows. */
  @cached get leafHeaders(): Map<string, GridHeader> {
    const last = this.headerGroups[this.headerGroups.length - 1]
    return new Map((last?.headers ?? []).map(header => [header.column.id, header]))
  }

  /** The group header rows, above the leaf header row. They are not virtualized. */
  @cached get groupRows(): Array<{ key: string; aria: number; cells: GroupSlot[] }> {
    const all = this.columns.all
    return this.headerGroups.slice(0, -1).map((group, depth) => {
      let at = 0
      const cells: GroupSlot[] = []
      for (const header of group.headers) {
        const leaves = all.slice(at, at + header.colSpan)
        const first = leaves[0]
        const size = leaves.reduce((n, c) => n + sizeOf(c), 0)
        const pin = first?.getIsPinned?.() ?? false
        const inset = first && pin ? this.insetOf(first, pin) : 0
        cells.push({
          key: header.id,
          header,
          label: header.isPlaceholder ? '' : headerLabel(header),
          aria: at + 1,
          colSpan: header.colSpan,
          pin,
          style: columnStyle(size, pin, inset),
        })
        at += header.colSpan
      }
      return { key: group.id, aria: depth + 1, cells }
    })
  }

  /** The sticky inset of a pinned column: the sizes of the pinned columns nearer the edge. */
  private insetOf(column: GridColumn, pin: 'start' | 'end'): number {
    const list = pin === 'start' ? this.columns.start : this.columns.end
    const i = list.findIndex(c => c.id === column.id)
    const nearer = pin === 'start' ? list.slice(0, Math.max(i, 0)) : list.slice(i + 1)
    return nearer.reduce((n, c) => n + sizeOf(c), 0)
  }

  headerLabelFor = (column: GridColumn) => {
    const header = this.leafHeaders.get(column.id)
    return header ? headerLabel(header) : column.id
  }

  get leafHeaderRow() {
    return this.headerRowCount
  }

  /** The size of the sizer element: the rows, scaled above the cap (ADR 0003). */
  get sizerStyle() {
    return htmlSafe(`block-size: ${px(this.bodyHeight)}; inline-size: ${px(this.totalWidth)}`)
  }

  get bodyHeight() {
    const height = sizerSize({ totalSize: this.rowState.totalSize, viewportSize: 0 })
    return Math.max(height - this.headerHeight, 0)
  }

  get bodyStyle() {
    return htmlSafe(`block-size: ${px(this.bodyHeight)}; inline-size: ${px(this.totalWidth)}`)
  }

  get rowWidthStyle() {
    return htmlSafe(`inline-size: ${px(this.totalWidth)}`)
  }

  private view(
    index: number,
    start: number,
    shift: number,
    held: boolean,
  ): RowView | SkeletonView | null {
    if (index >= this.rowCount) return null
    // The real position in the body: the virtual start, moved by the scaled shift (ADR 0003).
    const top = clamp(
      start + shift - this.headerHeight,
      0,
      Math.max(this.bodyHeight - this.rowHeight, 0),
    )
    const style = htmlSafe(`transform: translateY(${px(top)}); inline-size: ${px(this.totalWidth)}`)
    const model = this.args.rowModel
    const level = model?.tree ? model.levelAt?.(index) : undefined
    const row = this.rowAt(index)
    if (!row) {
      const failed = model?.failedAt?.(index) ?? false
      return { row: undefined, id: `loading-${index}`, index, held, failed, style, level }
    }
    const group = model?.groupAt?.(index)
    return { row, id: this.rowIdOf(row), index, held, style, level, group }
  }

  /**
   * The row slots. A row keeps its slot while it is in range, so the slot element and its
   * cells stay. A row that comes into range takes a free slot. The active row keeps its slot
   * also when it leaves the range: this is the held row (ADR 0002), with its DOM focus.
   */
  @cached get slots(): Array<RowView | SkeletonView | null> {
    const items = this.rowState.virtualItems
    const shift = this.scale.shift
    const active = this.activeIndex
    const wanted = new Map<number, number>(items.map(item => [item.index, item.start]))
    if (active >= 0 && !wanted.has(active)) {
      wanted.set(active, this.headerHeight + active * this.rowHeight)
    }
    return this.pool
      .assign([...wanted.keys()])
      .map(index =>
        index === null ? null : this.view(index, wanted.get(index) ?? 0, shift, index === active),
      )
  }

  // Modifiers -------------------------------------------------------------------------------

  setup = modifier((scroller: HTMLElement) => {
    this._scroller = scroller
    this._element = scroller.parentElement
    const unbind = bindScaledInput(scroller, this.scale)
    const grid = scroller.parentElement
    const host = this.args.stateHost
    let detach: (() => void) | undefined
    // The modifier installs in the render transaction, and `syncRows` and `syncCols` already
    // read `rtl` and the row height. A tracked write must wait until the transaction ends.
    void waitForPromise(
      Promise.resolve().then(() => {
        if (this._scroller !== scroller) return
        // `.lt-grid` has the `dir` of `...attributes`; the root copies it for the overlay.
        const dir = grid && getComputedStyle(grid).direction === 'rtl' ? 'rtl' : 'ltr'
        if (dir !== this.dir) this.dir = dir
        if (grid) this.readRowHeight(grid)
        detach = host?.attach(this)
      }),
    )
    const onScroll = () => host?.notify()
    scroller.addEventListener('scroll', onScroll, { passive: true })
    let observer: MutationObserver | null = null
    if (grid) {
      // A new density preset changes the row height.
      observer = new MutationObserver(() => this.readRowHeight(grid))
      observer.observe(grid, { attributes: true, attributeFilter: ['data-lt-density', 'class'] })
    }
    return () => {
      scroller.removeEventListener('scroll', onScroll)
      detach?.()
      observer?.disconnect()
      unbind()
      this._scroller = null
      this._element = null
    }
  })

  /** Give the row virtualizer the current row count and sizes. It runs after render. */
  syncRows = modifier(
    (
      _el: HTMLElement,
      [count, rowHeight, overscan, headerHeight, footerHeight]: [
        number,
        number,
        number,
        number,
        number,
      ],
    ) => {
      this.rowState.setOptions({
        count,
        estimateSize: () => rowHeight,
        overscan,
        paddingStart: headerHeight,
        scrollPaddingStart: headerHeight,
        // The sticky total row covers the end of the view: a scroll to a row keeps it above.
        scrollPaddingEnd: footerHeight,
        scrollScale: this.scale,
      })
      this.rowState.virtualizer.measure()
      this.warnFullCells(count)
    },
  )

  /** Tell the row model the rows in view, and the query, after each render. */
  syncModel = modifier(
    (
      _el: HTMLElement,
      [model, start, end, query]: [GridRowModel | undefined, number, number, string | undefined],
    ) => {
      // The modifier tracks only the args it reads: read the query, so a new sort runs it again.
      void query
      model?.setRange(start, end)
    },
  )

  /** The first row in view and the row after the last, for `syncModel`. */
  get range(): [number, number] {
    const items = this.rowState.virtualItems
    const first = items[0]?.index ?? 0
    const last = items[items.length - 1]?.index ?? -1
    return [first, last + 1]
  }

  private _warned = false

  /**
   * In development, warn once when a full cell column is on a grid of more than 100,000 rows.
   * Each new row in view then makes new components, which is slow (ADR 0002). `warn` is a no-op
   * in production builds.
   */
  private warnFullCells(count: number) {
    if (this._warned || count <= FULL_CELL_ROW_LIMIT) return
    const full = this.columns.all.filter(isFull).map(column => column.id)
    if (full.length === 0) return
    this._warned = true
    warn(
      `LatticeGrid: the columns ${full.join(', ')} have full cell components on a grid of ` +
        `${count} rows. A full cell makes a new component for each row that scrolls into view. ` +
        `Use cellKind: 'cheap' for a cell with no local state.`,
      false,
      { id: 'ember-lattice.full-cells' },
    )
  }

  /** Give the column virtualizer the center column sizes and the pinned widths. */
  syncCols = modifier(
    (
      _el: HTMLElement,
      [sizes, startWidth, endWidth, rtl]: [ReadonlyArray<number>, number, number, boolean],
    ) => {
      this.colState.setOptions({
        horizontal: true,
        count: sizes.length,
        estimateSize: i => sizes[i] ?? DEFAULT_COLUMN_SIZE,
        overscan: 1,
        paddingStart: startWidth,
        paddingEnd: endWidth,
        scrollPaddingStart: startWidth,
        scrollPaddingEnd: endWidth,
        isRtl: rtl,
      })
      this.colState.virtualizer.measure()
    },
  )

  // Focus and keys ----------------------------------------------------------------------------

  private positionOf(target: EventTarget | null): CellPosition | null {
    if (!(target instanceof Element)) return null
    const cell = target.closest('[role="gridcell"], [role="columnheader"]')
    const row = cell?.closest('[role="row"]')
    if (!cell || !row || !this.contains(cell)) return null
    return {
      row: Number(row.getAttribute('aria-rowindex')),
      col: Number(cell.getAttribute('aria-colindex')),
    }
  }

  onFocusIn = (event: FocusEvent) => {
    const position = this.positionOf(event.target)
    if (!position || position.row < this.leafHeaderRow) return
    const active = this.activeCell
    if (active.row !== position.row || active.col !== position.col) this._active = position
  }

  private cellElement(position: CellPosition): HTMLElement | null {
    return (
      this._element?.querySelector<HTMLElement>(
        `.lt-row[aria-rowindex="${position.row}"] > [aria-colindex="${position.col}"]`,
      ) ?? null
    )
  }

  private focusActive = () => {
    this.cellElement(this.activeCell)?.focus()
  }

  /** Make a cell the active cell, scroll it into view, and focus it after the render. */
  private activate(position: CellPosition) {
    this._active = position
    const index = position.row - this.headerRowCount - 1
    if (index >= 0) this.rowState.virtualizer.scrollToIndex(index, { align: 'auto' })
    const centerIndex = position.col - this.columns.start.length - 1
    if (centerIndex >= 0 && centerIndex < this.columns.center.length) {
      this.colState.virtualizer.scrollToIndex(centerIndex, { align: 'auto' })
    }
    void waitForPromise(renderSettled().then(this.focusActive))
  }

  private get pageRows() {
    const height = this._scroller?.clientHeight ?? 0
    return Math.max(Math.floor((height - this.headerHeight) / this.rowHeight), 1)
  }

  onKeyDown = (event: KeyboardEvent) => {
    const position = this.positionOf(event.target)
    if (!position) return
    const target = event.target instanceof Element ? event.target : null
    const onCell = target?.matches('[role="gridcell"], [role="columnheader"]') ?? false
    const isHeader = position.row <= this.leafHeaderRow
    const ctrl = event.ctrlKey || event.metaKey

    if (event.key === 'Enter' && onCell) {
      event.preventDefault()
      if (isHeader) this.toggleSort(position, event)
      else this.activateCell(position)
      return
    }
    if (event.key === ' ' && onCell && !isHeader) {
      const row = this.rowAt(position.row - this.headerRowCount - 1)
      if (row?.toggleSelected && row.getCanSelect?.() !== false) {
        event.preventDefault()
        row.toggleSelected(event.shiftKey ? true : !row.getIsSelected?.())
      }
      return
    }
    if (ctrl && event.key.toLowerCase() === 'a' && onCell) {
      const table = this.args.table
      if (table.toggleAllRowsSelected && this.multiSelect) {
        event.preventDefault()
        table.toggleAllRowsSelected(true)
      }
      return
    }
    if (!onCell) return
    const next = moveCell(event, this.activeCell, {
      firstRow: this.leafHeaderRow,
      lastRow: this.headerRowCount + this.rowCount,
      colCount: this.colCount,
      pageRows: this.pageRows,
      rtl: this.rtl,
    })
    if (!next) return
    event.preventDefault()
    this.activate(next)
  }

  private columnAt(ariaCol: number): GridColumn | undefined {
    return this.columns.all[ariaCol - 1]
  }

  private activateCell(position: CellPosition) {
    const index = position.row - this.headerRowCount - 1
    if (this.args.rowModel?.groupAt?.(index)) {
      this.toggleGroup(index)
      return
    }
    const row = this.rowAt(index)
    const column = this.columnAt(position.col)
    if (row && column) this.args.onCellActivate?.({ row, column })
  }

  onDoubleClick = (event: MouseEvent) => {
    const position = this.positionOf(event.target)
    if (position && position.row > this.leafHeaderRow) this.activateCell(position)
  }

  get selectable() {
    return this.rowAt(0)?.toggleSelected !== undefined
  }

  get multiSelect() {
    return this.selectable && (this.rowAt(0)?.getCanMultiSelect?.() ?? false)
  }

  // Saved state (ADR 0011) -------------------------------------------------------------------

  /** The scroll offset (virtual px, ADR 0003) and the active cell that the user chose. */
  readState(): Required<GridHostState> {
    const active = this._active ? this.activeCell : null
    const row = active ? this.rowAt(active.row - this.headerRowCount - 1) : undefined
    const column = active ? this.columnAt(active.col) : undefined
    return {
      scroll: {
        top: this.rowState.virtualizer.scrollOffset ?? 0,
        left: this.colState.virtualizer.scrollOffset ?? 0,
      },
      activeCell: row && column ? { rowId: this.rowIdOf(row), columnId: column.id } : null,
    }
  }

  applyState(state: GridHostState) {
    if (state.scroll) {
      this.rowState.virtualizer.scrollToOffset(state.scroll.top)
      this.colState.virtualizer.scrollToOffset(state.scroll.left)
    }
    if (state.activeCell === undefined) return
    const ref = state.activeCell
    const col = ref ? this.columns.all.findIndex(c => c.id === ref.columnId) : -1
    // shortcut: a linear search of the rows (with a row model, only the loaded rows); index the IDs if this is slow.
    let index = -1
    for (let i = 0; ref && col >= 0 && i < this.rowCount; i++) {
      const row = this.rowAt(i)
      if (row && this.rowIdOf(row) === ref.rowId) {
        index = i
        break
      }
    }
    this._active = index < 0 ? null : { row: this.headerRowCount + index + 1, col: col + 1 }
  }

  // Sorting -------------------------------------------------------------------------------------

  private toggleSort(position: CellPosition, event: Event) {
    const column = this.columnAt(position.col)
    if (column?.getCanSort?.()) column.getToggleSortingHandler?.()?.(event)
  }

  onHeaderClick = (column: GridColumn, event: MouseEvent) => {
    if (this._suppressClick) {
      this._suppressClick = false
      return
    }
    if (column.getCanSort?.()) column.getToggleSortingHandler?.()?.(event)
  }

  // Resize --------------------------------------------------------------------------------------

  /** A separator needs the column resizing feature, and `enableResizing` not false. */
  canResize = (column: GridColumn) =>
    this.args.table.setColumnSizing !== undefined &&
    column.getSize !== undefined &&
    column.getCanResize?.() === true

  private resize(column: GridColumn, size: number) {
    const next = Math.round(clamp(size, MIN_COLUMN_SIZE, MAX_COLUMN_SIZE))
    this.args.table.setColumnSizing?.(old => ({ ...old, [column.id]: next }))
  }

  onResizeKey = (column: GridColumn, event: KeyboardEvent) => {
    const forward = this.rtl ? -1 : 1
    const step = event.key === 'ArrowRight' ? forward : event.key === 'ArrowLeft' ? -forward : 0
    if (step === 0) return
    event.preventDefault()
    event.stopPropagation()
    this.resize(column, sizeOf(column) + step * RESIZE_STEP)
  }

  onResizeStart = (column: GridColumn, event: PointerEvent) => {
    if (event.button !== 0) return
    event.preventDefault()
    event.stopPropagation()
    const handle = event.currentTarget
    if (!(handle instanceof HTMLElement)) return
    const cell = handle.parentElement ?? handle
    // Pointer px to CSS px: a transform on the page (a zoom, a scale) changes the ratio.
    const ratio = cell.offsetWidth > 0 ? cell.getBoundingClientRect().width / cell.offsetWidth : 1
    const startX = event.clientX
    const startSize = sizeOf(column)
    const direction = this.rtl ? -1 : 1
    const doc = handle.ownerDocument
    const move = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      this.resize(column, startSize + (direction * (e.clientX - startX)) / (ratio || 1))
    }
    const end = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      doc.removeEventListener('pointermove', move)
      doc.removeEventListener('pointerup', end)
      doc.removeEventListener('pointercancel', end)
      try {
        if (handle.hasPointerCapture(event.pointerId)) handle.releasePointerCapture(event.pointerId)
      } catch {
        // An event that a test makes has no pointer to capture.
      }
    }
    doc.addEventListener('pointermove', move)
    doc.addEventListener('pointerup', end)
    doc.addEventListener('pointercancel', end)
    try {
      handle.setPointerCapture(event.pointerId)
    } catch {
      // An event that a test makes has no pointer to capture.
    }
  }

  stopClick = (event: MouseEvent) => event.stopPropagation()

  // Reorder -------------------------------------------------------------------------------------

  onHeaderPointerDown = (column: GridColumn, event: PointerEvent) => {
    const table = this.args.table
    this._suppressClick = false
    if (event.button !== 0 || !table.setColumnOrder) return
    const header = event.currentTarget
    if (!(header instanceof HTMLElement)) return
    const doc = header.ownerDocument
    const startX = event.clientX
    let dragging = false
    const move = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      if (!dragging && Math.abs(e.clientX - startX) >= DRAG_THRESHOLD) {
        dragging = true
        header.setAttribute('data-dragging', '')
      }
    }
    const end = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      doc.removeEventListener('pointermove', move)
      doc.removeEventListener('pointerup', end)
      doc.removeEventListener('pointercancel', end)
      header.removeAttribute('data-dragging')
      if (!dragging || e.type === 'pointercancel') return
      // The click after a drag must not sort. The next press clears this.
      this._suppressClick = true
      const target = doc
        .elementFromPoint(e.clientX, e.clientY)
        ?.closest<HTMLElement>('.lt-header-cell[data-column-id]')
      const targetId = target && this.contains(target) ? target.dataset['columnId'] : undefined
      if (targetId && targetId !== column.id) this.moveColumn(column.id, targetId)
    }
    doc.addEventListener('pointermove', move)
    doc.addEventListener('pointerup', end)
    doc.addEventListener('pointercancel', end)
  }

  private moveColumn(sourceId: string, targetId: string) {
    const ids = this.args.table.getAllLeafColumns().map(c => c.id)
    const from = ids.indexOf(sourceId)
    const to = ids.indexOf(targetId)
    if (from < 0 || to < 0) return
    ids.splice(from, 1)
    ids.splice(to, 0, sourceId)
    this.args.table.setColumnOrder?.(ids)
  }

  <template>
    <div class='lt-grid-root' dir={{this.dir}}>
      <div
        class='lt-grid'
        role={{this.role}}
        aria-label={{@label}}
        aria-rowcount={{this.ariaRowCount}}
        aria-colcount={{this.colCount}}
        aria-multiselectable={{if this.multiSelect 'true'}}
        data-lt-density='normal'
        data-lt-borders='rows'
        style={{this.gridStyle}}
        ...attributes
        {{on 'focusin' this.onFocusIn}}
        {{on 'keydown' this.onKeyDown}}
        {{on 'dblclick' this.onDoubleClick}}
      >
        <div
          class='lt-scroller'
          {{this.setup}}
          {{VirtualScroll this.rowState}}
          {{VirtualScroll this.colState}}
          {{this.syncRows
            this.rowCount
            this.rowHeight
            this.overscan
            this.headerHeight
            this.footerHeight
          }}
          {{this.syncModel @rowModel this.rangeStart this.rangeEnd @rowModel.queryKey}}
          {{this.syncCols
            this.columns.centerSizes
            this.columns.startWidth
            this.columns.endWidth
            this.rtl
          }}
        >
          <div class='lt-sizer' style={{this.sizerStyle}}>
            <div class='lt-header' role='rowgroup'>
              {{#each this.groupRows key='key' as |group|}}
                <div
                  class='lt-row lt-header-row'
                  role='row'
                  aria-rowindex={{group.aria}}
                  style={{this.rowWidthStyle}}
                >
                  {{#each group.cells key='key' as |cell|}}
                    {{#if cell.header.isPlaceholder}}
                      <div class='lt-spacer' aria-hidden='true' style={{cell.style}}></div>
                    {{else}}
                      <div
                        class='lt-header-cell lt-group-header'
                        role='columnheader'
                        aria-colindex={{cell.aria}}
                        aria-colspan={{cell.colSpan}}
                        data-column-id={{cell.header.column.id}}
                        data-pinned={{isPinned cell.pin}}
                        tabindex='-1'
                        style={{cell.style}}
                      >
                        <span class='lt-header-label'>{{cell.label}}</span>
                      </div>
                    {{/if}}
                  {{/each}}
                </div>
              {{/each}}
              <div
                class='lt-row lt-header-row'
                role='row'
                aria-rowindex={{this.leafHeaderRow}}
                style={{this.rowWidthStyle}}
              >
                {{#each this.layout.slots key='key' as |slot|}}
                  {{#if slot.rendered}}
                    {{#if slot.gap}}
                      <div class='lt-spacer' aria-hidden='true' style={{slot.gap}}></div>
                    {{/if}}
                    <div
                      class='lt-header-cell'
                      role='columnheader'
                      aria-colindex={{slot.aria}}
                      aria-sort={{sortOf slot.column}}
                      data-column-id={{slot.column.id}}
                      data-pinned={{isPinned slot.pin}}
                      tabindex={{this.tabIndexFor this.leafHeaderRow slot.aria}}
                      style={{slot.style}}
                      {{on 'click' (fn this.onHeaderClick slot.column)}}
                      {{on 'pointerdown' (fn this.onHeaderPointerDown slot.column)}}
                    >
                      <span class='lt-header-label'>{{this.headerLabelFor slot.column}}</span>
                      {{#if (this.canResize slot.column)}}
                        <div
                          class='lt-resize-handle'
                          role='separator'
                          aria-orientation='vertical'
                          aria-valuenow={{slot.size}}
                          aria-valuemin={{MIN_COLUMN_SIZE}}
                          aria-valuemax={{MAX_COLUMN_SIZE}}
                          aria-label='Resize {{this.headerLabelFor slot.column}}'
                          tabindex='-1'
                          {{on 'pointerdown' (fn this.onResizeStart slot.column)}}
                          {{on 'keydown' (fn this.onResizeKey slot.column)}}
                          {{on 'click' this.stopClick}}
                        ></div>
                      {{/if}}
                    </div>
                  {{/if}}
                {{/each}}
                {{#if this.layout.tail}}
                  <div class='lt-spacer' aria-hidden='true' style={{this.layout.tail}}></div>
                {{/if}}
              </div>
            </div>
            <div class='lt-body' role='rowgroup' style={{this.bodyStyle}}>
              {{#each this.slots key='@index' as |view index|}}
                {{#if view}}
                  {{#let (asRowView view) (asSkeleton view) as |rowView skeleton|}}
                    {{#if rowView}}
                      <LatticeRow @grid={{this}} @view={{rowView}} @slot={{index}} />
                    {{else if skeleton}}
                      <SkeletonRow @grid={{this}} @view={{skeleton}} @slot={{index}} />
                    {{/if}}
                  {{/let}}
                {{/if}}
              {{/each}}
            </div>
            {{#if @rowModel.totalRow}}
              <div class='lt-footer' role='rowgroup' style={{this.footerStyle}}>
                <div
                  class='lt-row lt-total-row'
                  role='row'
                  aria-rowindex={{this.totalAriaRow}}
                  style={{this.rowWidthStyle}}
                >
                  {{#each this.layout.slots key='key' as |slot|}}
                    {{#if slot.rendered}}
                      {{#if slot.gap}}
                        <div class='lt-spacer' aria-hidden='true' style={{slot.gap}}></div>
                      {{/if}}
                      <div
                        class='lt-cell'
                        role='gridcell'
                        aria-colindex={{slot.aria}}
                        data-column-id={{slot.column.id}}
                        data-pinned={{isPinned slot.pin}}
                        style={{slot.style}}
                      >{{totalText @rowModel.totalRow slot}}</div>
                    {{/if}}
                  {{/each}}
                  {{#if this.layout.tail}}
                    <div class='lt-spacer' aria-hidden='true' style={{this.layout.tail}}></div>
                  {{/if}}
                </div>
              </div>
            {{/if}}
          </div>
        </div>
      </div>
      <div class='lt-overlay'></div>
    </div>
  </template>

  get rangeStart() {
    return this.range[0]
  }

  get rangeEnd() {
    return this.range[1]
  }

  /** All rows plus the header rows, or -1 when the row model does not know the count (ARIA). */
  get ariaRowCount() {
    const model = this.args.rowModel
    if (model && model.rowCount === null) return -1
    return this.rowCount + this.headerRowCount + (model?.totalRow ? 1 : 0)
  }

  get footerHeight() {
    return this.args.rowModel?.totalRow ? this.rowHeight : 0
  }

  /** The grand total row is after the last row. */
  get totalAriaRow() {
    return this.headerRowCount + this.rowCount + 1
  }

  /** The total row stays at the bottom of the view while the rows scroll. */
  get footerStyle() {
    return htmlSafe(
      `position: sticky; inset-block-end: 0; z-index: 2; inline-size: ${px(this.totalWidth)}`,
    )
  }

  get role() {
    return this.args.rowModel?.tree ? 'treegrid' : 'grid'
  }

  get overscan() {
    return this.args.overscan ?? DEFAULT_OVERSCAN
  }

  get gridStyle() {
    const height = this.args.rowHeight
    return height === undefined ? undefined : htmlSafe(`--lt-row-height: ${px(height)}`)
  }
}
