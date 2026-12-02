// LatticeGrid: the Grid surface (docs/m2-grid-contract.md). Rows recycle in slots, full cells
// are keyed by row ID, and the active row is held (ADR 0002). Pinned cells are sticky in one
// scroll container (ADR 0004). Above the element height cap, the rows scroll scaled (ADR 0003).
import Component from '@glimmer/component'
import { cached, tracked } from '@glimmer/tracking'
import { warn } from '@ember/debug'
import { fn, hash } from '@ember/helper'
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
import { inRange, toHtml, toTsv, tsvRowCount } from './clipboard.ts'
import { moveCell } from './keyboard.ts'
import { GridStateHandle } from './state-host.ts'
import type { GridHostState, GridStateTarget } from './state-host.ts'
import type { CellPosition } from './keyboard.ts'
import type {
  GridCell,
  GridContextTarget,
  GridEditCell,
  GridColumn,
  GridEditing,
  GridFind,
  GridGroupInfo,
  GridHeader,
  GridRange,
  GridRow,
  GridRowEditorField,
  GridRowModel,
  GridTable,
  LatticeCellSignature,
  LatticeHeaderSignature,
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
    /** The density preset on `.lt-grid` (`data-lt-density`). Default: `normal`. */
    density?: 'compact' | 'normal' | 'comfortable'
    /** The find hook: each cell gets `data-find-match` from `matchAt(rowId, columnId)`. */
    find?: GridFind
    /** A floating filter for each column: the grid adds a header row with one for each column. */
    floatingFilter?: ComponentLike<LatticeHeaderSignature>
    /** Called on a right click, Shift+F10 or the ContextMenu key on a body cell. */
    onCellContextMenu?: (target: GridContextTarget) => void
  }
  Blocks: {
    /** The side bar, at the inline end of `div.lt-grid-root`, outside `role=grid`. */
    sideBar: []
    /** A context menu, in `.lt-overlay`. It gets the request target and the grid actions. */
    contextMenu: [
      {
        target: GridContextTarget | null
        close: () => void
        copyText: (withHeaders?: boolean) => string
        pasteText: (text: string) => Promise<void>
      },
    ]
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
  /** The header slot component (`meta.lattice.header`). */
  headerSlot: ComponentLike<LatticeHeaderSignature> | null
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
  headerSlot: null,
} as const

/** The elements that a header slot or a floating filter can focus. */
const FOCUSABLE = 'button, input, select, textarea, [tabindex]'

/** A visually hidden live region: it stays in the accessibility tree. */
const LIVE_STYLE = htmlSafe(
  'position: absolute; inline-size: 1px; block-size: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap',
)
/** With a side bar, the root puts the grid and the side bar in one line. */
const SPLIT_STYLE = htmlSafe('display: flex; align-items: stretch')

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
            data-range-edge={{@grid.rangeEdge @view.index slot.aria}}
            data-column-id={{slot.column.id}}
            data-pinned={{isPinned slot.pin}}
            data-dirty={{if (@grid.isDirty @view.row slot.column) ''}}
            data-find-match={{@grid.findMatch @view.row slot.column}}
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

  /** The header rows: the group rows, the leaf header row and the floating filter row. */
  get headerRowCount() {
    return this.leafHeaderRow + (this.args.floatingFilter ? 1 : 0)
  }

  /** The `aria-rowindex` of the floating filter row, or 0 when there is none. */
  get floatingRow() {
    return this.args.floatingFilter ? this.leafHeaderRow + 1 : 0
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
      row: clamp(active.row, this.leafHeaderRow, lastRow),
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

  findMatch = (row: GridRow, column: GridColumn) => this.args.find?.matchAt(row.id, column.id)

  get density() {
    return this.args.density ?? 'normal'
  }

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
        headerSlot: lattice?.header ?? null,
      }
    }

    let inset = 0
    start.forEach((column, i) => {
      slots.push(cell(column, i + 1, 'start', inset))
      inset += sizeOf(column)
    })

    // The center range, and the active column, so the one tab stop stays in the DOM.
    const indexes = new Set(this.colState.virtualItems.map(item => item.index))
    // The edited column also stays, so the editor can follow its cell.
    for (const col of [this.activeCell.col, this._editPosition?.col ?? 0]) {
      const i = col - start.length - 1
      if (i >= 0 && i < center.length) indexes.add(i)
    }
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

  /** The `aria-rowindex` of the leaf header row: the last row of column headers. */
  get leafHeaderRow() {
    return Math.max(this.headerGroups.length, 1)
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
  private activate(position: CellPosition, focus = true) {
    this._active = position
    const index = position.row - this.headerRowCount - 1
    if (index >= 0) this.rowState.virtualizer.scrollToIndex(index, { align: 'auto' })
    const centerIndex = position.col - this.columns.start.length - 1
    if (centerIndex >= 0 && centerIndex < this.columns.center.length) {
      this.colState.virtualizer.scrollToIndex(centerIndex, { align: 'auto' })
    }
    if (focus) void waitForPromise(renderSettled().then(this.focusActive))
  }

  private get pageRows() {
    const height = this._scroller?.clientHeight ?? 0
    return Math.max(Math.floor((height - this.headerHeight) / this.rowHeight), 1)
  }

  onKeyDown = (event: KeyboardEvent) => {
    this._keyMenu = false
    const position = this.positionOf(event.target)
    if (!position) return
    const target = event.target instanceof Element ? event.target : null
    const onCell = target?.matches('[role="gridcell"], [role="columnheader"]') ?? false
    const isHeader = position.row <= this.headerRowCount
    const ctrl = event.ctrlKey || event.metaKey

    if (!onCell && event.key === 'Escape') {
      this.leaveWidget(event)
      return
    }
    if (onCell && !isHeader && this.menuKey(event)) {
      event.preventDefault()
      this.openContextMenu(position, true)
      return
    }
    if (onCell && isHeader && (event.key === 'F2' || position.row === this.floatingRow)) {
      // F2 (and Enter on a floating filter cell) moves the focus into the cell's control.
      if (event.key === 'F2' || event.key === 'Enter') {
        event.preventDefault()
        this.enterWidget(position)
        return
      }
    }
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

  /** Shift+F10 and the ContextMenu key (APG). */
  private menuKey(event: KeyboardEvent) {
    return (event.key === 'F10' && event.shiftKey) || event.key === 'ContextMenu'
  }

  /** F2 or Enter: focus the first control in a header slot or a floating filter cell. */
  private enterWidget(position: CellPosition) {
    const cell = this.cellElement(position)
    const scope = position.row === this.floatingRow ? cell : cell?.querySelector('.lt-header-slot')
    scope?.querySelector<HTMLElement>(FOCUSABLE)?.focus()
  }

  /** Escape in a header slot or a floating filter: the focus goes back to its cell. */
  private leaveWidget(event: KeyboardEvent) {
    const target = event.target instanceof Element ? event.target : null
    if (event.defaultPrevented || !target?.closest('.lt-header-slot, .lt-floating-cell')) return
    // A menu or a dialog in the slot handles its own Escape.
    if (target.closest('[role="menu"], [role="dialog"]')) return
    const cell = target.closest<HTMLElement>('[role="gridcell"], [role="columnheader"]')
    if (!cell) return
    event.preventDefault()
    cell.focus()
  }

  // Context menu ------------------------------------------------------------------------------

  /** The cell of the open context menu, for the `contextMenu` block. */
  @tracked contextTarget: GridContextTarget | null = null
  /** True after a key opened the menu: the `contextmenu` event of the same key is ignored. */
  private _keyMenu = false

  private openContextMenu(position: CellPosition, keyboard: boolean, x = 0, y = 0) {
    const row = this.rowAt(position.row - this.headerRowCount - 1)
    const column = this.columnAt(position.col)
    if (!row || !column) return false
    if (keyboard) {
      this._keyMenu = true
      const box = this.cellElement(position)?.getBoundingClientRect()
      x = box?.left ?? 0
      y = box?.bottom ?? 0
    } else if (this.activeCell.row !== position.row || this.activeCell.col !== position.col) {
      this._active = position
      this.focusSelection(position)
    }
    const target = { row, column, x, y, keyboard }
    this.contextTarget = target
    this.args.onCellContextMenu?.(target)
    return true
  }

  /** A right click on a body cell. With no hook and no block, the browser menu opens. */
  onContextMenu = (hasMenu: boolean, event: MouseEvent) => {
    if (this._keyMenu) {
      this._keyMenu = false
      event.preventDefault()
      return
    }
    if (!hasMenu && !this.args.onCellContextMenu) return
    const position = this.positionOf(event.target)
    if (!position || position.row <= this.headerRowCount) return
    // The focus goes to the cell now, before the menu opens, as a press of a real pointer does.
    this.cellElement(position)?.focus()
    if (this.openContextMenu(position, false, event.clientX, event.clientY)) event.preventDefault()
  }

  closeMenu = () => {
    this.contextTarget = null
  }

  /** The selection as TSV, for a menu "Copy". With headers: the header labels come first. */
  copyText = (withHeaders = false) =>
    this.selection
      .map(range => {
        const rows = this.cellsOf(range).map(row => row.map(c => this.textFor(c.row, c.column)))
        if (!withHeaders) return toTsv(rows)
        const columns = this.columns.all.slice(range.minColumnIndex, range.maxColumnIndex + 1)
        return toTsv([columns.map(this.headerLabelFor), ...rows])
      })
      .join('\n')

  /** Pastes TSV at the start corner of the last range, through `@editing` (one undo step). */
  pasteText = async (text: string) => {
    const editing = this.args.editing
    const origin = this.selection[this.selection.length - 1]
    if (!editing || !origin) return
    const { minRowIndex: row, minColumnIndex: col } = origin
    // With `@rowModel`, a paste that reaches a row that is not loaded is refused as a whole.
    const last = Math.min(row + tsvRowCount(text), this.rowCount)
    for (let i = row; i < last; i++) {
      if (!this.rowAt(i)) {
        this.liveMessage = 'Paste refused: some rows are not loaded.'
        return
      }
    }
    await editing.paste(text, (r, c) => this.cellRefAt(row + r, col + c))
  }

  // Live region -------------------------------------------------------------------------------

  /** The last grid message (a sort, a refused paste), for the live region. */
  @tracked liveMessage = ''

  get countMessage() {
    const count = this.args.rowModel ? this.args.rowModel.rowCount : this.rowCount
    return count === null ? '' : `${count} ${count === 1 ? 'row' : 'rows'}`
  }

  private announceSort(column: GridColumn) {
    const label = this.headerLabelFor(column)
    const sorted = column.getIsSorted?.()
    this.liveMessage = sorted
      ? `Sorted by ${label}, ${sorted === 'asc' ? 'ascending' : 'descending'}`
      : `Sort removed from ${label}`
  }

  // Scroll to a cell --------------------------------------------------------------------------

  /** The index of a row by its ID (with a row model: of a loaded row), or -1. */
  private indexOfRow(rowId: string) {
    // shortcut: a linear search of the rows (with a row model, only the loaded rows); index the IDs if this is slow.
    for (let i = 0; i < this.rowCount; i++) {
      const row = this.rowAt(i)
      if (row && this.rowIdOf(row) === rowId) return i
    }
    return -1
  }

  scrollToCell(rowId: string, columnId: string): boolean {
    const col = this.columns.all.findIndex(c => c.id === columnId)
    const index = col < 0 ? -1 : this.indexOfRow(rowId)
    if (index < 0) return false
    this.activate({ row: this.headerRowCount + index + 1, col: col + 1 }, false)
    return true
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
    if (position && position.row > this.headerRowCount) this.activateCell(position)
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

  /** True when the table has the cell selection feature: ranges of cells. */
  get cellSelectable() {
    return this.args.table.getCellSelectionBounds !== undefined
  }

  /** Client rows use the engine ranges. With `@rowModel`, the grid owns one range. */
  get engineRanges() {
    return this.cellSelectable && !this.args.rowModel
  }

  /** The grid range with `@rowModel`: two corners as 0-based row and column indexes. */
  @tracked private _range: { anchor: [number, number]; focus: [number, number] } | null = null

  /** The cell ranges, or the active cell as a range when there is no range. */
  @cached get selection(): GridRange[] {
    const ranges = this.engineRanges ? (this.args.table.getCellSelectionBounds?.() ?? []) : []
    if (ranges.length > 0) return [...ranges]
    const own = this.args.rowModel ? this._range : null
    if (own) {
      const [r1, c1] = own.anchor
      const [r2, c2] = own.focus
      return [
        {
          minRowIndex: Math.min(r1, r2),
          maxRowIndex: Math.max(r1, r2),
          minColumnIndex: Math.min(c1, c2),
          maxColumnIndex: Math.max(c1, c2),
        },
      ]
    }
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

  /** The logical edges of the ranges that a cell sits on, for the range borders of the theme. */
  rangeEdge = (index: number, ariaCol: number) => {
    if (!this.cellSelectable) return undefined
    const col = ariaCol - 1
    const edges = new Set<string>()
    for (const range of this.selection) {
      if (!inRange(range, index, col)) continue
      if (index === range.minRowIndex) edges.add('block-start')
      if (index === range.maxRowIndex) edges.add('block-end')
      if (col === range.minColumnIndex) edges.add('inline-start')
      if (col === range.maxColumnIndex) edges.add('inline-end')
    }
    const order = ['block-start', 'block-end', 'inline-start', 'inline-end']
    return edges.size > 0 ? order.filter(edge => edges.has(edge)).join(' ') : undefined
  }

  /** The fill handle is on the end corner of the last range. */
  isFillCorner = (index: number, ariaCol: number) => {
    // shortcut: no fill handle with `@rowModel`; the fill grows an engine range.
    if (!this.args.editing || !this.engineRanges) return false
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
    this._range = null
    if (!this.engineRanges) return
    const cell = this.cellRefAt(position.row - this.headerRowCount - 1, position.col - 1)
    if (cell) this.args.table.setFocusedCell?.(cell.row.id, cell.column.id)
  }

  /** Shift+arrows extend the last range; Ctrl+A selects all cells. */
  private rangeKey(event: KeyboardEvent): boolean {
    const table = this.args.table
    if (!this.cellSelectable) return false
    if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'a') {
      event.preventDefault()
      if (this.engineRanges) table.selectAllCells?.()
      else this._range = { anchor: [0, 0], focus: [this.rowCount - 1, this.colCount - 1] }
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
    if (!this.engineRanges) {
      this.extendOwnRange(direction)
      return true
    }
    if (!table.getFocusedCell?.()) this.focusSelection(this.activeCell)
    table.extendCellSelection?.(direction as 'up' | 'down' | 'left' | 'right')
    return true
  }

  /** Moves the focus corner of the grid range (`@rowModel`), from the active cell at first. */
  private extendOwnRange(direction: string) {
    const start: [number, number] = [this.activeIndex, this.activeCell.col - 1]
    const range = this._range ?? { anchor: start, focus: start }
    const [row, col] = range.focus
    const step = { up: [-1, 0], down: [1, 0], left: [0, -1], right: [0, 1] }[direction] ?? [0, 0]
    const focus: [number, number] = [
      clamp(row + (step[0] ?? 0), 0, this.rowCount - 1),
      clamp(col + (step[1] ?? 0), 0, this.colCount - 1),
    ]
    this._range = { anchor: range.anchor, focus }
  }

  /** The engine cell under a mouse event, for a press (a range start) or a drag. */
  private engineCell(target: EventTarget | null) {
    if (!this.engineRanges) return undefined
    const position = this.positionOf(target)
    if (!position || position.row <= this.headerRowCount) return undefined
    const cell = this.cellRefAt(position.row - this.headerRowCount - 1, position.col - 1)
    return cell?.row.getAllCellsByColumnId()[cell.column.id]
  }

  /** A press starts a range; Shift extends the last range, Ctrl adds a range (the engine). */
  onMouseDown = (event: MouseEvent) => {
    this._keyMenu = false
    if (event.button !== 0) return
    // shortcut: a press ends the grid range (`@rowModel`); Shift+click does not extend it yet.
    if (this.onBodyCell(event.target)) this._range = null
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
    return position !== null && position.row > this.headerRowCount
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
    const text = event.clipboardData?.getData('text/plain')
    if (!this.args.editing || !text || !this.onBodyCell(event.target)) return
    event.preventDefault()
    void waitForPromise(this.pasteText(text))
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
    const editing = this.args.editing
    return editing?.active || editing?.activeRow ? this._editPosition : null
  }

  /** The edit mode of the edited column: `popup` puts the editor under the cell. */
  get editMode() {
    return this.args.editing?.active?.column.columnDef.meta?.lattice?.editMode ?? 'cell'
  }

  /** The fields of a full-row edit: the rendered columns that `@editing` can edit. */
  get rowEditFields(): GridRowEditorField[] {
    const editing = this.args.editing
    const row = editing?.activeRow
    if (!editing || !row) return []
    return this.layout.slots
      .filter(slot => slot.rendered && editing.canEdit({ row, column: slot.column }))
      .map(slot => ({
        column: slot.column,
        id: `${this.editorId}-${slot.column.id}`,
        label: this.headerLabelFor(slot.column),
      }))
  }

  /** The 1-based number of the edited row, for the name of the row editor. */
  get editRowNumber() {
    return this._editPosition ? this._editPosition.row - this.headerRowCount : 0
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
    let focusId = this.editorId
    if (editing.mode === 'row' && editing.beginRow) {
      // Full-row edit: one editor for each column; the focus goes to the field of the cell.
      editing.beginRow(cell.row, this.columns.all)
      focusId = `${this.editorId}-${cell.column.id}`
    } else {
      editing.begin(cell, typed ? event.key : undefined)
    }
    void waitForPromise(
      renderSettled().then(() => this._element?.ownerDocument.getElementById(focusId)?.focus()),
    )
    return true
  }

  /** Escape cancels; Enter commits and moves down; Tab commits and moves to the inline end. */
  onEditorKeyDown = (event: KeyboardEvent) => {
    const editing = this.args.editing
    if (!editing?.active && !editing?.activeRow) return
    const edited = this.editPosition ?? this.activeCell
    if (event.key === 'Escape') {
      event.preventDefault()
      editing.cancel()
      this.activate(edited)
      return
    }
    if (editing.activeRow) {
      // Full-row edit: Tab moves between the fields; Enter saves the row and moves down.
      if (event.key !== 'Enter') return
      event.preventDefault()
      void waitForPromise(this.commitRowAndMove(editing, edited, event.shiftKey ? -1 : 1))
      return
    }
    const back = event.shiftKey ? -1 : 1
    const step = event.key === 'Enter' ? [back, 0] : event.key === 'Tab' ? [0, back] : null
    if (!step) return
    event.preventDefault()
    void waitForPromise(this.commitAndMove(editing, edited, step[0] ?? 0, step[1] ?? 0))
  }

  private async commitRowAndMove(editing: GridEditing, { row, col }: CellPosition, rows: number) {
    if (!(await editing.commitRow?.())) return
    const next = {
      row: clamp(row + rows, this.headerRowCount + 1, this.headerRowCount + this.rowCount),
      col,
    }
    this.activate(next)
    this.focusSelection(next)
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
   * Puts the editor on the edited cell. It measures where the editor lands and moves it by the
   * difference, so it works in any containing block and with a scaled page. It does this again
   * on each scroll, so the editor follows its cell. The edited row is held (ADR 0002, amendment 1):
   * when the cell leaves the view, the editor is clipped, not hidden, so its control keeps focus.
   */
  placeEditor = modifier((editor: HTMLElement, [position]: [CellPosition | null]) => {
    const scroller = this._scroller
    const place = () => {
      const cell = position && this.cellElement(position)
      const view = scroller?.getBoundingClientRect()
      if (!cell || !view) return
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
      // A popup editor opens under the cell, so the cell stays in view.
      const below = editor.dataset['ltEditMode'] === 'popup' ? box.height : 0
      editor.style.top = px((box.top + below - at.top) / (scale || 1))
      editor.style.left = px((box.left - at.left) / (scale || 1))
      // The sticky header and the total row cover the ends of the view.
      const ratio = scroller && scroller.offsetHeight > 0 ? view.height / scroller.offsetHeight : 1
      const top = view.top + this.headerHeight * ratio
      const bottom = view.bottom - this.footerHeight * ratio
      const out =
        box.bottom <= top || box.top >= bottom || box.right <= view.left || box.left >= view.right
      editor.toggleAttribute('data-lt-offscreen', out)
      editor.style.clipPath = out ? 'inset(50%)' : ''
    }
    place()
    scroller?.addEventListener('scroll', place, { passive: true })
    return () => scroller?.removeEventListener('scroll', place)
  })

  /**
   * Puts the row editor over the edited row, and each field over its cell, by measurement as in
   * `placeEditor`. It does this again on each scroll.
   */
  placeRowEditor = modifier((box: HTMLElement, [position]: [CellPosition | null]) => {
    const scroller = this._scroller
    const place = () => {
      const row =
        position &&
        this._element?.querySelector<HTMLElement>(
          `.lt-body .lt-row[aria-rowindex="${position.row}"]`,
        )
      const view = scroller?.getBoundingClientRect()
      if (!row || !view || !scroller) return
      Object.assign(box.style, {
        position: 'absolute',
        top: '0px',
        left: '0px',
        width: px(scroller.clientWidth),
        minHeight: px(row.offsetHeight),
      })
      const at = box.getBoundingClientRect()
      const scale = box.offsetWidth > 0 ? at.width / box.offsetWidth : 1
      const rowBox = row.getBoundingClientRect()
      box.style.top = px((rowBox.top - at.top) / (scale || 1))
      box.style.left = px((view.left - at.left) / (scale || 1))
      for (const field of box.querySelectorAll<HTMLElement>('[data-column-id]')) {
        const id = field.dataset['columnId'] ?? ''
        const cell = row.querySelector<HTMLElement>(`[data-column-id="${CSS.escape(id)}"]`)
        if (!cell) continue
        const cellBox = cell.getBoundingClientRect()
        Object.assign(field.style, {
          position: 'absolute',
          top: '0px',
          left: px((cellBox.left - view.left) / (scale || 1)),
          width: px(cell.offsetWidth),
          height: px(cell.offsetHeight),
        })
      }
    }
    place()
    scroller?.addEventListener('scroll', place, { passive: true })
    return () => scroller?.removeEventListener('scroll', place)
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
    const index = ref && col >= 0 ? this.indexOfRow(ref.rowId) : -1
    this._active = index < 0 ? null : { row: this.headerRowCount + index + 1, col: col + 1 }
  }

  // Sorting -------------------------------------------------------------------------------------

  private toggleSort(position: CellPosition, event: Event) {
    const column = this.columnAt(position.col)
    if (column) this.sortBy(column, event)
  }

  private sortBy(column: GridColumn, event: Event) {
    if (!column.getCanSort?.()) return
    column.getToggleSortingHandler?.()?.(event)
    this.announceSort(column)
  }

  /** True for an event from a header slot: it does not sort or drag the column. */
  private inSlot = (event: Event) =>
    event.target instanceof Element && event.target.closest('.lt-header-slot') !== null

  onHeaderClick = (column: GridColumn, event: MouseEvent) => {
    if (this._suppressClick) {
      this._suppressClick = false
      return
    }
    if (!this.inSlot(event)) this.sortBy(column, event)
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
    if (event.button !== 0 || !table.setColumnOrder || this.inSlot(event)) return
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
    <div class='lt-grid-root' dir={{this.dir}} style={{if (has-block 'sideBar') SPLIT_STYLE}}>
      <div
        class='lt-grid'
        role={{this.role}}
        aria-label={{@label}}
        aria-rowcount={{this.ariaRowCount}}
        aria-colcount={{this.colCount}}
        aria-multiselectable={{if this.multiselectable 'true'}}
        data-lt-density={{this.density}}
        data-lt-borders='rows'
        style={{this.gridStyle (has-block 'sideBar')}}
        ...attributes
        {{on 'focusin' this.onFocusIn}}
        {{on 'keydown' this.onKeyDown}}
        {{on 'dblclick' this.onDoubleClick}}
        {{on 'mousedown' this.onMouseDown}}
        {{on 'mouseover' this.onMouseOver}}
        {{on 'copy' this.onCopy}}
        {{on 'cut' this.onCut}}
        {{on 'paste' this.onPaste}}
        {{on 'contextmenu' (fn this.onContextMenu (has-block 'contextMenu'))}}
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
                      {{#if slot.headerSlot}}
                        <span class='lt-header-slot'><slot.headerSlot
                            @column={{slot.column}}
                          /></span>
                      {{/if}}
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
              {{#if @floatingFilter}}
                <div
                  class='lt-row lt-header-row lt-floating-row'
                  role='row'
                  aria-rowindex={{this.floatingRow}}
                  style={{this.rowWidthStyle}}
                >
                  {{#each this.layout.slots key='key' as |slot|}}
                    {{#if slot.rendered}}
                      {{#if slot.gap}}
                        <div class='lt-spacer' aria-hidden='true' style={{slot.gap}}></div>
                      {{/if}}
                      <div
                        class='lt-header-cell lt-floating-cell'
                        role='gridcell'
                        aria-colindex={{slot.aria}}
                        data-column-id={{slot.column.id}}
                        data-pinned={{isPinned slot.pin}}
                        tabindex={{this.tabIndexFor this.floatingRow slot.aria}}
                        style={{slot.style}}
                      >
                        <@floatingFilter @column={{slot.column}} />
                      </div>
                    {{/if}}
                  {{/each}}
                  {{#if this.layout.tail}}
                    <div class='lt-spacer' aria-hidden='true' style={{this.layout.tail}}></div>
                  {{/if}}
                </div>
              {{/if}}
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
      {{#if (has-block 'sideBar')}}
        <div class='lt-side-bar-region'>{{yield to='sideBar'}}</div>
      {{/if}}
      <div class='lt-live' role='status' style={{LIVE_STYLE}}>
        <span data-live='message'>{{this.liveMessage}}</span>
        <span data-live='edit'>{{@editing.message}}</span>
        <span data-live='count'>{{this.countMessage}}</span>
      </div>
      {{! The keys of the editor do not reach role=grid: the overlay is outside it. }}
      <div class='lt-overlay' {{on 'keydown' this.onEditorKeyDown}}>
        {{yield
          (hash
            target=this.contextTarget
            close=this.closeMenu
            copyText=this.copyText
            pasteText=this.pasteText
          )
          to='contextMenu'
        }}
        {{#if @editing}}
          {{#if @editing.active}}
            <div
              class='lt-editor'
              data-lt-edit-state={{@editing.state}}
              data-lt-edit-mode={{this.editMode}}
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
          {{#let @editing.RowEditor @editing.activeRow as |RowEditor row|}}
            {{#if RowEditor}}
              {{#if row}}
                <div
                  class='lt-row-editor'
                  role='group'
                  aria-label='Edit row {{this.editRowNumber}}'
                  data-lt-edit-state={{@editing.state}}
                  {{this.placeRowEditor this.editPosition}}
                >
                  <RowEditor
                    @row={{row}}
                    @fields={{this.rowEditFields}}
                    @values={{this.rowDraft}}
                    @onChange={{this.setRowValue}}
                  />
                  {{#each @editing.errors as |error|}}
                    <div class='lt-editor-error' role='alert'>{{error}}</div>
                  {{/each}}
                </div>
              {{/if}}
            {{/if}}
          {{/let}}
        {{/if}}
      </div>
    </div>
  </template>

  get rowDraft() {
    return this.args.editing?.rowDraft ?? {}
  }

  setRowValue = (columnId: string, value: unknown) =>
    this.args.editing?.setRowValue?.(columnId, value)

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

  /** The row height when `@rowHeight` is given, and the flex size beside a side bar. */
  gridStyle = (split: boolean) => {
    const height = this.args.rowHeight
    const style =
      (height === undefined ? '' : `--lt-row-height: ${px(height)}; `) +
      (split ? 'flex: 1 1 auto; min-inline-size: 0' : '')
    return style === '' ? undefined : htmlSafe(style)
  }
}
