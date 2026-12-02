// LatticeGrid: the Grid surface (docs/m2-grid-contract.md). Rows recycle in slots, full cells
// are keyed by row ID, and the active row is held (ADR 0002). Pinned cells are sticky in one
// scroll container (ADR 0004). Above the element height cap, the rows scroll scaled (ADR 0003).
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { warn } from '@ember/debug'
import { fn } from '@ember/helper'
import { guidFor } from '@ember/object/internals'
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
import { inRange, toHtml, toTsv } from './clipboard.ts'
import { moveCell } from './keyboard.ts'
import { GridStateHandle } from './state-host.ts'
import type { GridHostState, GridStateTarget } from './state-host.ts'
import type { CellPosition } from './keyboard.ts'
import type {
  GridCell,
  GridEditCell,
  GridColumn,
  GridEditing,
  GridGroupInfo,
  GridHeader,
  GridRange,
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
    /** The editing plug-in: an `EditController` from `@ember-lattice/editing`. */
    editing?: GridEditing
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

const cellText = (row: GridRow, column: GridColumn) => formatValue(column, row.getValue(column.id))

const formatValue = (column: GridColumn, value: unknown) => {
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
            aria-selected={{@grid.cellSelected @view.index slot.aria}}
            data-column-id={{slot.column.id}}
            data-pinned={{isPinned slot.pin}}
            data-dirty={{if (@grid.isDirty @view.row slot.column) ''}}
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
              {{@grid.textFor @view.row slot.column}}
            {{/if}}
            {{#if (@grid.isFillCorner @view.index slot.aria)}}
              <div
                class='lt-fill-handle'
                aria-hidden='true'
                {{on 'pointerdown' @grid.onFillStart}}
              ></div>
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

  valueFor = (row: GridRow, column: GridColumn) => {
    const pending = this.args.editing?.pendingValue(row.id, column.id)
    return pending ? pending.value : row.getValue(column.id)
  }

  /** The text of a cheap cell: a staged or saving value of `@editing` first. */
  textFor = (row: GridRow, column: GridColumn) => {
    const pending = this.args.editing?.pendingValue(row.id, column.id)
    return pending ? formatValue(column, pending.value) : cellText(row, column)
  }

  isDirty = (row: GridRow, column: GridColumn) =>
    this.args.editing?.isDirty(row.id, column.id) ?? false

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
    // The active row and the edited row keep their slots outside the range (ADR 0002).
    const edited = this.editPosition ? this.editPosition.row - this.headerRowCount - 1 : -1
    for (const held of [active, edited]) {
      if (held >= 0 && !wanted.has(held)) {
        wanted.set(held, this.headerHeight + held * this.rowHeight)
      }
    }
    return this.pool
      .assign([...wanted.keys()])
      .map(index =>
        index === null
          ? null
          : this.view(index, wanted.get(index) ?? 0, shift, index === active || index === edited),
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

    if (onCell && !isHeader && this.editKey(event, position)) return
    if (onCell && !isHeader && this.rangeKey(event)) return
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
    this.focusSelection(next)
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

  get multiselectable() {
    return this.multiSelect || this.cellSelectable
  }

  // Ranges (the engine cell selection) ------------------------------------------------------

  /** True when the table has the engine cell selection (client rows only). */
  get cellSelectable() {
    return this.args.table.getCellSelectionBounds !== undefined && !this.args.rowModel
  }

  /** The cell ranges, or the active cell as a range when there is no range. */
  @cached get selection(): GridRange[] {
    const ranges = this.args.table.getCellSelectionBounds?.() ?? []
    if (ranges.length > 0) return [...ranges]
    const index = this.activeIndex
    const col = this.activeCell.col - 1
    if (index < 0) return []
    return [{ minRowIndex: index, maxRowIndex: index, minColumnIndex: col, maxColumnIndex: col }]
  }

  /** `aria-selected` of a cell: in a range (or the active cell when there is no range). */
  cellSelected = (index: number, ariaCol: number) => {
    if (!this.cellSelectable) return undefined
    return this.selection.some(range => inRange(range, index, ariaCol - 1)) ? 'true' : 'false'
  }

  /** The fill handle is on the end corner of the last range. */
  isFillCorner = (index: number, ariaCol: number) => {
    if (!this.args.editing || !this.cellSelectable) return false
    const range = this.selection[this.selection.length - 1]
    return range?.maxRowIndex === index && range.maxColumnIndex === ariaCol - 1
  }

  /** The cell at 0-based display indexes, or undefined outside the loaded rows. */
  cellRefAt(index: number, col: number): GridEditCell | undefined {
    const row = index >= 0 ? this.rowAt(index) : undefined
    const column = this.columns.all[col]
    return row && column ? { row, column } : undefined
  }

  /** The cells of a range, row by row. */
  private cellsOf(range: GridRange): GridEditCell[][] {
    const rows: GridEditCell[][] = []
    // shortcut: a range of all rows makes one array of all its cells; stream it if copies of 1M rows are slow.
    for (let i = range.minRowIndex; i <= range.maxRowIndex; i++) {
      const row: GridEditCell[] = []
      for (let c = range.minColumnIndex; c <= range.maxColumnIndex; c++) {
        const cell = this.cellRefAt(i, c)
        if (cell) row.push(cell)
      }
      rows.push(row)
    }
    return rows
  }

  /** Makes the cell at a position the one-cell range: a move with no Shift. */
  private focusSelection(position: CellPosition) {
    if (!this.cellSelectable) return
    const cell = this.cellRefAt(position.row - this.headerRowCount - 1, position.col - 1)
    if (cell) this.args.table.setFocusedCell?.(cell.row.id, cell.column.id)
  }

  /** Shift+arrows extend the last range; Ctrl+A selects all cells. */
  private rangeKey(event: KeyboardEvent): boolean {
    const table = this.args.table
    if (!this.cellSelectable) return false
    if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'a') {
      event.preventDefault()
      table.selectAllCells?.()
      return true
    }
    const forward = this.rtl ? 'left' : 'right'
    const back = this.rtl ? 'right' : 'left'
    const directions = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: back, ArrowRight: forward }
    const direction =
      event.shiftKey && !event.ctrlKey
        ? directions[event.key as keyof typeof directions]
        : undefined
    if (!direction) return false
    event.preventDefault()
    if (!table.getFocusedCell?.()) this.focusSelection(this.activeCell)
    table.extendCellSelection?.(direction as 'up' | 'down' | 'left' | 'right')
    return true
  }

  /** The engine cell under a mouse event, for a press (a range start) or a drag. */
  private engineCell(target: EventTarget | null) {
    if (!this.cellSelectable) return undefined
    const position = this.positionOf(target)
    if (!position || position.row <= this.leafHeaderRow) return undefined
    const cell = this.cellRefAt(position.row - this.headerRowCount - 1, position.col - 1)
    return cell?.row.getAllCellsByColumnId()[cell.column.id]
  }

  /** A press starts a range; Shift extends the last range, Ctrl adds a range (the engine). */
  onMouseDown = (event: MouseEvent) => {
    if (event.button !== 0) return
    // A press on a cell outside the editor ends the edit with a commit, as in a spreadsheet.
    const editing = this.args.editing
    if (editing?.active && this.onBodyCell(event.target)) void waitForPromise(editing.commit())
    this.engineCell(event.target)?.getSelectionStartHandler?.(this._element?.ownerDocument)(event)
  }

  onMouseOver = (event: MouseEvent) => {
    this.engineCell(event.target)?.getSelectionExtendHandler?.()(event)
  }

  // Clipboard ---------------------------------------------------------------------------------

  private onBodyCell(target: EventTarget | null) {
    const position = this.positionOf(target)
    return position !== null && position.row > this.leafHeaderRow
  }

  /** Puts the ranges on the clipboard as TSV and HTML. False: not a copy from a body cell. */
  private writeClipboard(event: ClipboardEvent): boolean {
    const data = event.clipboardData
    if (!data || !this.onBodyCell(event.target)) return false
    // shortcut: many ranges copy one after the other; a spreadsheet refuses a copy of many ranges.
    const blocks = this.selection.map(range =>
      this.cellsOf(range).map(row => row.map(cell => this.textFor(cell.row, cell.column))),
    )
    data.setData('text/plain', blocks.map(toTsv).join('\n'))
    data.setData('text/html', blocks.map(toHtml).join(''))
    event.preventDefault()
    return true
  }

  onCopy = (event: ClipboardEvent) => {
    this.writeClipboard(event)
  }

  /** A copy, then a clear of the cells through `@editing` (one undo step). */
  onCut = (event: ClipboardEvent) => {
    const editing = this.args.editing
    if (!editing || !this.writeClipboard(event)) return
    const cells = this.selection.flatMap(range => this.cellsOf(range).flat())
    void waitForPromise(editing.clear(cells))
  }

  /** Pastes TSV at the start corner of the last range, through `@editing` (one undo step). */
  onPaste = (event: ClipboardEvent) => {
    const editing = this.args.editing
    const text = event.clipboardData?.getData('text/plain')
    const origin = this.selection[this.selection.length - 1]
    if (!editing || !text || !origin || !this.onBodyCell(event.target)) return
    event.preventDefault()
    const { minRowIndex: row, minColumnIndex: col } = origin
    void waitForPromise(editing.paste(text, (r, c) => this.cellRefAt(row + r, col + c)))
  }

  // Fill handle -------------------------------------------------------------------------------

  /** A drag of the fill handle: down or to the inline end, whichever is farther. */
  onFillStart = (event: PointerEvent) => {
    const editing = this.args.editing
    const source = this.selection[this.selection.length - 1]
    if (event.button !== 0 || !editing || !source) return
    event.preventDefault()
    event.stopPropagation()
    const doc = this._element?.ownerDocument ?? document
    let down = 0
    let right = 0
    const track = (e: PointerEvent) => {
      const position = this.positionOf(doc.elementFromPoint(e.clientX, e.clientY))
      if (!position) return
      const rows = position.row - this.headerRowCount - 1 - source.maxRowIndex
      const cols = position.col - 1 - source.maxColumnIndex
      down = rows >= cols ? Math.max(rows, 0) : 0
      right = rows >= cols ? 0 : Math.max(cols, 0)
    }
    const move = (e: PointerEvent) => {
      if (e.pointerId === event.pointerId) track(e)
    }
    const end = (e: PointerEvent) => {
      if (e.pointerId !== event.pointerId) return
      doc.removeEventListener('pointermove', move)
      doc.removeEventListener('pointerup', end)
      doc.removeEventListener('pointercancel', end)
      if (e.type === 'pointercancel') return
      track(e)
      if (down > 0 || right > 0) void waitForPromise(this.fill(editing, source, down, right))
    }
    doc.addEventListener('pointermove', move)
    doc.addEventListener('pointerup', end)
    doc.addEventListener('pointercancel', end)
  }

  private async fill(editing: GridEditing, range: GridRange, down: number, right: number) {
    const { minRowIndex, maxRowIndex, minColumnIndex, maxColumnIndex } = range
    const span = (from: number, to: number) =>
      Array.from({ length: to - from + 1 }, (_, i) => from + i)
    const at = (r: number, c: number) => this.cellRefAt(r, c)
    const real = (cells: Array<GridEditCell | undefined>) => cells.filter(c => c !== undefined)
    const lines =
      down > 0
        ? span(minColumnIndex, maxColumnIndex).map(c => ({
            source: real(span(minRowIndex, maxRowIndex).map(r => at(r, c))),
            target: real(span(1, down).map(k => at(maxRowIndex + k, c))),
          }))
        : span(minRowIndex, maxRowIndex).map(r => ({
            source: real(span(minColumnIndex, maxColumnIndex).map(c => at(r, c))),
            target: real(span(1, right).map(k => at(r, maxColumnIndex + k))),
          }))
    await editing.fill(lines)
    // The range grows over the filled cells.
    const first = at(minRowIndex, minColumnIndex)
    const last = at(
      Math.min(maxRowIndex + down, this.rowCount - 1),
      Math.min(maxColumnIndex + right, this.colCount - 1),
    )
    if (first && last) {
      this.args.table.selectCellRange?.({
        anchorRowId: first.row.id,
        anchorColumnId: first.column.id,
        focusRowId: last.row.id,
        focusColumnId: last.column.id,
      })
    }
  }

  // Cell edit (`@editing`) --------------------------------------------------------------------

  editorId = `${guidFor(this)}-editor`

  /** The cell in edit, as `aria-rowindex` and `aria-colindex`. It can differ from the active cell. */
  @tracked private _editPosition: CellPosition | null = null

  get editPosition(): CellPosition | null {
    return this.args.editing?.active ? this._editPosition : null
  }

  get editInvalid() {
    return (this.args.editing?.errors.length ?? 0) > 0
  }

  /** Enter or F2 opens the editor; a typed key opens it with the key; Ctrl+Z and Ctrl+Y. */
  private editKey(event: KeyboardEvent, position: CellPosition): boolean {
    const editing = this.args.editing
    if (!editing) return false
    const ctrl = event.ctrlKey || event.metaKey
    const key = event.key.toLowerCase()
    if (ctrl && (key === 'z' || key === 'y')) {
      event.preventDefault()
      void waitForPromise(key === 'y' || event.shiftKey ? editing.redo() : editing.undo())
      return true
    }
    const cell = this.cellRefAt(position.row - this.headerRowCount - 1, position.col - 1)
    if (!cell || !editing.canEdit(cell)) return false
    // Space stays the row selection key.
    const typed = event.key.length === 1 && event.key !== ' ' && !ctrl && !event.altKey
    if (event.key !== 'Enter' && event.key !== 'F2' && !typed) return false
    event.preventDefault()
    this._editPosition = position
    editing.begin(cell, typed ? event.key : undefined)
    void waitForPromise(
      renderSettled().then(() =>
        this._element?.ownerDocument.getElementById(this.editorId)?.focus(),
      ),
    )
    return true
  }

  /** Escape cancels; Enter commits and moves down; Tab commits and moves to the inline end. */
  onEditorKeyDown = (event: KeyboardEvent) => {
    const editing = this.args.editing
    if (!editing?.active) return
    const edited = this.editPosition ?? this.activeCell
    if (event.key === 'Escape') {
      event.preventDefault()
      editing.cancel()
      this.activate(edited)
      return
    }
    const back = event.shiftKey ? -1 : 1
    const step = event.key === 'Enter' ? [back, 0] : event.key === 'Tab' ? [0, back] : null
    if (!step) return
    event.preventDefault()
    void waitForPromise(this.commitAndMove(editing, edited, step[0] ?? 0, step[1] ?? 0))
  }

  private async commitAndMove(
    editing: GridEditing,
    { row, col }: CellPosition,
    rows: number,
    cols: number,
  ) {
    if (!(await editing.commit())) return
    const next = {
      row: clamp(row + rows, this.headerRowCount + 1, this.headerRowCount + this.rowCount),
      col: clamp(col + cols, 1, this.colCount),
    }
    this.activate(next)
    this.focusSelection(next)
  }

  /**
   * Puts the editor on the active cell. It measures where the editor lands and moves it by the
   * difference, so it works in any containing block and with a scaled page.
   */
  placeEditor = modifier((editor: HTMLElement, [position]: [CellPosition | null]) => {
    const cell = position && this.cellElement(position)
    if (!cell) return
    Object.assign(editor.style, {
      position: 'absolute',
      top: '0px',
      left: '0px',
      width: px(cell.offsetWidth),
      minHeight: px(cell.offsetHeight),
    })
    const box = cell.getBoundingClientRect()
    const at = editor.getBoundingClientRect()
    const scale = editor.offsetWidth > 0 ? at.width / editor.offsetWidth : 1
    // shortcut: the editor stays where it opened when the grid scrolls; follow the cell if users scroll while they edit.
    editor.style.top = px((box.top - at.top) / (scale || 1))
    editor.style.left = px((box.left - at.left) / (scale || 1))
  })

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
        aria-multiselectable={{if this.multiselectable 'true'}}
        data-lt-density='normal'
        data-lt-borders='rows'
        style={{this.gridStyle}}
        ...attributes
        {{on 'focusin' this.onFocusIn}}
        {{on 'keydown' this.onKeyDown}}
        {{on 'dblclick' this.onDoubleClick}}
        {{on 'mousedown' this.onMouseDown}}
        {{on 'mouseover' this.onMouseOver}}
        {{on 'copy' this.onCopy}}
        {{on 'cut' this.onCut}}
        {{on 'paste' this.onPaste}}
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
      {{! The keys of the editor do not reach role=grid: the overlay is outside it. }}
      <div class='lt-overlay' {{on 'keydown' this.onEditorKeyDown}}>
        {{#if @editing}}
          {{#if @editing.active}}
            <div
              class='lt-editor'
              data-lt-edit-state={{@editing.state}}
              {{this.placeEditor this.editPosition}}
            >
              <@editing.Editor
                @cell={{@editing.active}}
                @id={{this.editorId}}
                @label={{this.headerLabelFor @editing.active.column}}
                @value={{@editing.draft}}
                @onChange={{@editing.setDraft}}
                @invalid={{this.editInvalid}}
              />
              {{#each @editing.errors as |error|}}
                <div class='lt-editor-error' role='alert'>{{error}}</div>
              {{/each}}
            </div>
          {{/if}}
        {{/if}}
      </div>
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
