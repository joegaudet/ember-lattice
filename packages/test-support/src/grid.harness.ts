import {
  ByRole,
  ChildHarness,
  ComponentHarness,
  createQuery,
  Harness,
  nth,
  role,
  timeoutFor,
} from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector, WaitOptions } from '@harnessed-ts/core'
import { LazyQuery } from './lazy-query.ts'
import { dragPointer, liveText, sendClipboard, sendKey, withRefusal } from './in-page.ts'
import type { ClipboardResult, DragPoint } from './in-page.ts'

/** The modifier keys for `GridHarness.press`, with the names of `KeyboardEventInit`. */
export type Modifiers = Pick<KeyboardEventInit, 'altKey' | 'ctrlKey' | 'metaKey' | 'shiftKey'>

export type SortDirection = 'ascending' | 'descending' | 'none'

/** The end of a drag: a cell, or a point in client coordinates (also outside the grid). */
export type DragTarget = CellPosition | DragPoint

export interface DragOptions {
  /**
   * How long the pointer stays at the target before the release, in ms. While it stays at an
   * edge, the grid scrolls (ADR 0029). Default 0.
   */
  holdMs?: number
}

export interface CellPosition {
  /** The 0-based data row. */
  rowIndex: number
  /** The `data-column-id` of the cell. */
  column: string
}

interface LocatedCell {
  row: Query
  cell: Query
  rowAria: number
  columnId: string
}

const PREFIX = '@ember-lattice/test-support:'

/** The roles of a body cell: a data cell, or a row header (the row number column). */
const CELL_ROLES = ['gridcell', 'rowheader'] as const

/** A grid with server groups is a `treegrid` (contract section 7). */
export type GridRole = 'grid' | 'treegrid'
const GRID_ROLES: readonly GridRole[] = ['grid', 'treegrid']

/**
 * The grid element, for the actions that the harnessed `Query` API does not have: scroll,
 * pointer drag, a key with modifiers, double click. These work only with an in-page driver
 * (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
 */
function gridElement(scope: readonly Selector[]): HTMLElement {
  if (globalThis.document === undefined) {
    throw new Error(`${PREFIX} this action needs an in-page driver (ember or dom).`)
  }
  const host = scope.findLast(
    selector => selector.type === 'role' && GRID_ROLES.includes(selector.role as GridRole),
  )
  const name = host?.type === 'role' ? host.options?.name : undefined
  const kind = host?.type === 'role' ? host.role : 'grid'
  // shortcut: finds the grid in the whole document, not in the parent scope; scope it if pages show two grids with one name.
  const grids = [...document.querySelectorAll<HTMLElement>(`[role="${kind}"]`)].filter(grid => {
    const label = grid.getAttribute('aria-label') ?? ''
    if (name === undefined) return true
    return name instanceof RegExp ? name.test(label) : label === name
  })
  if (grids.length !== 1) {
    throw new Error(`${PREFIX} expected 1 grid named "${String(name)}", found ${grids.length}.`)
  }
  return grids[0]!
}

function columnSelector(kind: string, columnId: string): string {
  return `[role="${kind}"][data-column-id="${CSS.escape(columnId)}"]`
}

/** The one match, or `undefined`. More than one match is an error, as in harnessed. */
async function only(
  list: Query,
  match: (query: Query) => Promise<boolean>,
  what: string,
): Promise<Query | undefined> {
  const found = await list.filter(match)
  if (found.length > 1) throw new Error(`${PREFIX} ${found.length} matches for ${what}.`)
  return found[0]
}

/** The name of a header: its `aria-label` (the label, without the slot controls), else its text. */
async function headerName(header: Query): Promise<string> {
  return (await header.attribute('aria-label')) ?? (await header.text())
}

/**
 * A column header. From `GridHarness.headers()` it is a list (`count`, `nth`, `map`); from
 * `GridHarness.header(name)` it is the one header with that label.
 */
@Harness({ host: role('columnheader') })
export class HeaderCellHarness extends ComponentHarness {
  readonly #located: Query | undefined

  constructor(
    env: EnvConfig,
    parentScope: readonly Selector[] = [],
    locate?: () => Promise<Query | undefined>,
  ) {
    super(env, parentScope)
    this.#located =
      locate === undefined
        ? undefined
        : new LazyQuery(this._parentScope, this._hostSelector, locate)
  }

  override get self(): Query {
    return this.#located ?? super.self
  }

  async text(): Promise<string> {
    return this.self.text()
  }

  async sort(): Promise<SortDirection> {
    return ((await this.self.attribute('aria-sort')) ?? 'none') as SortDirection
  }

  /** True when the header is the tab stop (`tabindex=0`), for example after Ctrl+Home. */
  async isActive(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) === '0'
  }

  /** Clicks the header. With modifiers (Shift adds a sort) it sends a `click` event. */
  async toggleSort(modifiers?: Modifiers): Promise<void> {
    if (modifiers === undefined) {
      await this.self.click()
      return
    }
    const id = (await this.self.attribute('data-column-id')) ?? ''
    const header = gridElement(this._scope).querySelector(columnSelector('columnheader', id))
    if (header === null) throw new Error(`${PREFIX} the header "${id}" is not rendered.`)
    header.dispatchEvent(
      new MouseEvent('click', { bubbles: true, cancelable: true, composed: true, ...modifiers }),
    )
    await this.self.waitFor('visible')
  }

  /** The `aria-valuenow` of the resize separator: the column width in px. */
  async resizeValue(): Promise<number> {
    return Number((await this.#handle()).getAttribute('aria-valuenow'))
  }

  /** Focuses the resize separator and presses a key on it: ArrowLeft or ArrowRight resize. */
  async resizeWithKey(key: string): Promise<void> {
    const handle = await this.#handle()
    handle.focus()
    sendKey(handle, key)
    await this.self.waitFor('visible')
  }

  async #handle(): Promise<HTMLElement> {
    const id = (await this.self.attribute('data-column-id')) ?? ''
    const handle = gridElement(this._scope).querySelector<HTMLElement>(
      `${columnSelector('columnheader', id)} [role="separator"]`,
    )
    if (handle === null) throw new Error(`${PREFIX} the header "${id}" has no resize handle.`)
    return handle
  }

  /** The `inline-size` in px from the inline style. It is not scaled by the test container. */
  async width(): Promise<number> {
    const style = (await this.self.attribute('style')) ?? ''
    return Number.parseFloat(/(?:^|;)\s*inline-size:\s*([\d.]+)px/.exec(style)?.[1] ?? 'NaN')
  }

  async isPinned(): Promise<'start' | 'end' | null> {
    return (await this.self.attribute('data-pinned')) as 'start' | 'end' | null
  }

  /** Drags the resize handle by `dx` CSS px: pointerdown, pointermove, pointerup. */
  async resizeBy(dx: number): Promise<void> {
    const handle = await this.#handle()
    const box = handle.getBoundingClientRect()
    const x = Math.round(box.left + box.width / 2)
    const init: PointerEventInit = {
      bubbles: true,
      cancelable: true,
      composed: true,
      pointerId: 1,
      pointerType: 'mouse',
      isPrimary: true,
      button: 0,
      clientY: Math.round(box.top + box.height / 2),
    }
    handle.dispatchEvent(new PointerEvent('pointerdown', { ...init, clientX: x, buttons: 1 }))
    handle.dispatchEvent(new PointerEvent('pointermove', { ...init, clientX: x + dx, buttons: 1 }))
    handle.dispatchEvent(new PointerEvent('pointerup', { ...init, clientX: x + dx, buttons: 0 }))
    await this.self.waitFor('visible')
  }
}

/** One body cell. Get it from `GridHarness.cell()`. It finds its cell again on each call. */
@Harness({ host: role('gridcell') })
export class CellHarness extends ComponentHarness {
  readonly #locate: () => Promise<LocatedCell | undefined>
  readonly #cell: Query
  readonly #row: Query

  constructor(
    env: EnvConfig,
    parentScope: readonly Selector[],
    locate: () => Promise<LocatedCell | undefined>,
  ) {
    super(env, parentScope)
    this.#locate = locate
    this.#cell = new LazyQuery(
      this._parentScope,
      this._hostSelector,
      async () => (await locate())?.cell,
    )
    this.#row = new LazyQuery(this._parentScope, role('row'), async () => (await locate())?.row)
  }

  override get self(): Query {
    return this.#cell
  }

  async text(): Promise<string> {
    return this.self.text()
  }

  async focus(): Promise<void> {
    await this.self.focus()
  }

  /** True when the cell is the tab stop (`tabindex=0`). */
  async isActive(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) === '0'
  }

  /** True when the row of the cell has `aria-selected=true`. */
  async isSelected(): Promise<boolean> {
    return (await this.#row.attribute('aria-selected')) === 'true'
  }

  /** True when the cell is in a cell range (`aria-selected=true` on the cell, M6). */
  async isInRange(): Promise<boolean> {
    return (await this.self.attribute('aria-selected')) === 'true'
  }

  /** True when the cell has a staged value of a batch edit (`data-dirty`, M6). */
  async isDirty(): Promise<boolean> {
    return (await this.self.attribute('data-dirty')) !== null
  }

  /** The find mark of the cell (`data-find-match`, contract section 9), or null. */
  async findMatch(): Promise<'current' | 'match' | null> {
    const value = await this.self.attribute('data-find-match')
    return value === 'current' || value === 'match' ? value : null
  }

  /** The `aria-level` of the row of the cell, in a treegrid (contract section 7). */
  async level(): Promise<number> {
    return Number(await this.#row.attribute('aria-level'))
  }

  /** True when the row of the cell has `aria-expanded=true`: an open group or tree row. */
  async isExpanded(): Promise<boolean> {
    return (await this.#row.attribute('aria-expanded')) === 'true'
  }

  /** Clicks the expand or collapse button in the cell (the first cell of a group row). */
  async toggleGroup(): Promise<void> {
    const button = (await this.#element()).querySelector<HTMLElement>('button')
    if (button === null) throw new Error(`${PREFIX} the cell has no expand button.`)
    button.click()
    await this.self.waitFor('visible')
  }

  async click(): Promise<void> {
    await this.self.click()
  }

  /**
   * Presses a key on this cell, also when it is not the tab stop. Without modifiers it uses the
   * driver's own key press. With modifiers it sends `keydown` and `keyup` events.
   */
  async press(key: string, modifiers?: Modifiers): Promise<void> {
    if (modifiers === undefined) {
      await this.self.press(key)
      return
    }
    sendKey(await this.#element(), key, modifiers)
    await this.self.waitFor('visible')
  }

  /** Two clicks, then a `dblclick` event, as a browser sends them. */
  async doubleClick(): Promise<void> {
    await this.self.click()
    await this.self.click()
    const element = await this.#element()
    element.dispatchEvent(
      new MouseEvent('dblclick', { bubbles: true, cancelable: true, composed: true, detail: 2 }),
    )
    await this.self.waitFor('visible')
  }

  /** The cell element, for the in-page actions. */
  async #element(): Promise<Element> {
    const found = await this.#locate()
    const element =
      found &&
      gridElement(this._scope).querySelector(
        `.lt-body [role="row"][aria-rowindex="${found.rowAria}"] > [data-column-id="${CSS.escape(found.columnId)}"]`,
      )
    if (!element) throw new Error(`${PREFIX} the cell is not rendered.`)
    return element
  }
}

/**
 * The Lattice grid (`role=grid` or `role=treegrid`). Use `GridHarness.named(env, label)` to find a grid by its
 * accessible name. It reads only the DOM and the ARIA attributes in the M2 grid contract.
 */
@Harness({ host: role('grid') })
export class GridHarness extends ComponentHarness {
  @ByRole('columnheader') private accessor headerCells!: Query
  @ChildHarness(HeaderCellHarness) private accessor headerList!: HeaderCellHarness

  /**
   * The grid with this accessible name (`aria-label`). Give `'treegrid'` for a grid with server
   * groups (contract section 7).
   */
  static named<T extends GridHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    label: string,
    parentScope: readonly Selector[] = [],
    kind: GridRole = 'grid',
  ): T {
    const grid = new this(env, parentScope)
    grid._scope = [...parentScope, role(kind, { name: label })]
    return grid
  }

  /** The number of data rows: `aria-rowcount` minus the header rows and the total row. */
  async rowCount(): Promise<number> {
    const count = Number(await this.self.attribute('aria-rowcount'))
    return count - (await this.headerRowCount()) - (await this.#footerRowCount())
  }

  async columnCount(): Promise<number> {
    return Number(await this.self.attribute('aria-colcount'))
  }

  /** The `aria-rowindex` of each rendered body row, in ascending order. */
  async renderedRowIndexes(): Promise<number[]> {
    const indexes = await this.#bodyRows().map(row => row.attribute('aria-rowindex'))
    return indexes.map(Number).sort((a, b) => a - b)
  }

  /** The number of header rows: the group header rows and the leaf header row. */
  headerRowCount(): Promise<number> {
    return createQuery(this._env, this.#rowGroup(0), role('row')).count()
  }

  /** The `data-column-id` of each leaf column header (the last header row), in DOM order. */
  async columnIds(): Promise<string[]> {
    const leafRow = nth(role('row'), (await this.headerRowCount()) - 1)
    const headers = createQuery(this._env, [...this.#rowGroup(0), leafRow], role('columnheader'))
    return headers.map(async header => (await header.attribute('data-column-id')) ?? '')
  }

  /** The number of rendered body cells. The grid renders only the rows and columns in view. */
  async renderedCellCount(): Promise<number> {
    const counts = CELL_ROLES.map(kind =>
      createQuery(this._env, this.#rowGroup(1), role(kind)).count(),
    )
    return (await Promise.all(counts)).reduce((sum, count) => sum + count, 0)
  }

  /** The number of elements in the grid with `tabindex=0`. A grid has one tab stop. */
  async tabStopCount(): Promise<number> {
    return gridElement(this._scope).querySelectorAll('[tabindex="0"]').length
  }

  /** The height in CSS px of a rendered row (`offsetHeight`, not scaled by a transform). */
  async rowHeight(rowIndex: number): Promise<number> {
    return (await this.#rowElement(rowIndex)).offsetHeight
  }

  /** The `translateY` in px of a rendered row: its place in the body, set by the virtualizer. */
  async rowOffset(rowIndex: number): Promise<number> {
    const style = (await this.#rowElement(rowIndex)).getAttribute('style') ?? ''
    return Number.parseFloat(/translateY\(([-\d.]+)px\)/.exec(style)?.[1] ?? 'NaN')
  }

  /** Clicks the select checkbox (`role=checkbox`) in a rendered row. */
  async toggleRowSelection(rowIndex: number): Promise<void> {
    const rowAria = rowIndex + (await this.headerRowCount()) + 1
    const rows = await this.#bodyRows().map(row => row.attribute('aria-rowindex'))
    const index = rows.indexOf(String(rowAria))
    if (index === -1) throw new Error(`${PREFIX} row ${rowIndex} is not rendered.`)
    const rowScope = [...this.#rowGroup(1), nth(role('row'), index)]
    await createQuery(this._env, rowScope, role('checkbox')).click()
  }

  /** All column headers, also group headers, in DOM order (header rows from top to bottom). */
  headers(): HeaderCellHarness {
    return this.headerList
  }

  /** The column header with this name: its label, without the controls of a header slot. */
  header(name: string): HeaderCellHarness {
    return new HeaderCellHarness(this._env, this._scope, () =>
      only(
        this.headerCells,
        async header => (await headerName(header)) === name,
        `header "${name}"`,
      ),
    )
  }

  /**
   * The body cell at a 0-based data row. `column` is a `data-column-id` or a header name.
   * The cell is absent when its row is not rendered.
   */
  cell(rowIndex: number, column: string): CellHarness {
    return new CellHarness(this._env, this._scope, async () => {
      const id = await this.#columnId(column)
      if (id === undefined) return undefined
      const rowAria = rowIndex + (await this.headerRowCount()) + 1
      return this.#findCell(async cell => (await cell.attribute('data-column-id')) === id, rowAria)
    })
  }

  /** The position of the cell with `tabindex=0`, or `null`. */
  async activeCell(): Promise<CellPosition | null> {
    const found = await this.#findActive()
    if (found === undefined) return null
    return { rowIndex: found.rowAria - (await this.headerRowCount()) - 1, column: found.columnId }
  }

  /**
   * Scrolls `.lt-scroller` so that the row is at the top, then waits until the row renders.
   * Above the scaled-scroll cap (ADR 0003) it maps the offset with the same ratio as the grid.
   */
  async scrollToRow(rowIndex: number, options?: WaitOptions): Promise<void> {
    const grid = gridElement(this._scope)
    const scroller = grid.querySelector<HTMLElement>('.lt-scroller')
    const sizer = grid.querySelector<HTMLElement>('.lt-sizer')
    const firstRow = grid.querySelector<HTMLElement>('.lt-body [role="row"]')
    if (scroller === null || sizer === null || firstRow === null) {
      throw new Error(
        `${PREFIX} scrollToRow needs .lt-scroller, .lt-sizer and a rendered body row.`,
      )
    }
    const rowHeight = firstRow.offsetHeight
    // The sticky header scrolls with the body, so both ranges include it. The real range comes
    // from the scroller, so it does not depend on how the theme sizes the sizer.
    const headerHeight = grid.querySelector<HTMLElement>('.lt-header')?.offsetHeight ?? 0
    const virtualRange = (await this.rowCount()) * rowHeight + headerHeight - scroller.clientHeight
    const realRange = scroller.scrollHeight - scroller.clientHeight
    const ratio = realRange >= virtualRange || realRange <= 0 ? 1 : virtualRange / realRange
    scroller.scrollTop = (rowIndex * rowHeight) / ratio

    const rowAria = rowIndex + (await this.headerRowCount()) + 1
    const timeout = timeoutFor(options?.timeout)
    const deadline = Date.now() + timeout
    do {
      if (Date.now() > deadline) {
        throw new Error(`${PREFIX} row ${rowIndex} did not render in ${timeout} ms.`)
      }
      // The scroll event comes before the next frame; the grid then renders, and the driver settles.
      await new Promise(resolve => requestAnimationFrame(resolve))
      await this.self.waitFor('visible', options)
    } while (grid.querySelector(`.lt-body [role="row"][aria-rowindex="${rowAria}"]`) === null)
  }

  /**
   * A drag of a cell range with the pointer: a press on the `from` cell, a move to `to`, a hold
   * of `holdMs` ms, and a release. `to` can be a point outside the grid: the grid scrolls at the
   * edge, and the range grows to the cell at the edge (ADR 0029). Needs an in-page driver.
   */
  async dragRange(from: CellPosition, to: DragTarget, options: DragOptions = {}): Promise<void> {
    const start = await this.#cellAt(from)
    await dragPointer(start, await this.#pointOf(to), options.holdMs)
    await this.self.waitFor('visible')
  }

  /**
   * A drag of a row by its drag handle (`meta.lattice.rowDrag`) to a cell or a point, with a hold
   * of `holdMs` ms before the drop. Needs an in-page driver.
   */
  async dragRow(rowIndex: number, to: DragTarget, options: DragOptions = {}): Promise<void> {
    const row = await this.#rowElement(rowIndex)
    const handle = row.querySelector('.lt-row-drag-handle')
    if (handle === null) throw new Error(`${PREFIX} row ${rowIndex} has no drag handle.`)
    await dragPointer(handle, await this.#pointOf(to), options.holdMs)
    await this.self.waitFor('visible')
  }

  /**
   * A copy, as Ctrl+C does: a real `copy` event on the element with the focus. The result has
   * the clipboard text, or the reason when the grid refused the copy (ADR 0028). A refused copy
   * writes nothing, so `handled` is false. Needs an in-page driver.
   */
  async copy(): Promise<ClipboardResult> {
    const grid = gridElement(this._scope)
    const result = sendClipboard('copy')
    await this.self.waitFor('visible')
    return withRefusal(grid, result)
  }

  /** The text of the grid message in the live region: for example a refused copy or paste. */
  async liveMessage(): Promise<string> {
    return liveText(gridElement(this._scope), 'message')
  }

  /**
   * Presses a key on the active cell. Without modifiers it uses the driver's own key press.
   * With modifiers it sends `keydown` and `keyup` events (in-page drivers only).
   */
  async press(key: string, modifiers?: Modifiers): Promise<void> {
    if (modifiers === undefined) {
      const found = await this.#findActive()
      if (found === undefined) throw new Error(`${PREFIX} the grid has no active cell.`)
      await found.cell.press(key)
      return
    }
    const active = gridElement(this._scope).querySelector<HTMLElement>(
      ':is([role="gridcell"], [role="rowheader"])[tabindex="0"]',
    )
    if (active === null) throw new Error(`${PREFIX} the grid has no active cell.`)
    active.focus()
    for (const type of ['keydown', 'keyup']) {
      active.dispatchEvent(
        new KeyboardEvent(type, {
          key,
          bubbles: true,
          cancelable: true,
          composed: true,
          ...modifiers,
        }),
      )
    }
    await this.self.waitFor('visible')
  }

  async #cellAt(position: CellPosition): Promise<HTMLElement> {
    const row = await this.#rowElement(position.rowIndex)
    const id = (await this.#columnId(position.column)) ?? position.column
    const cell = row.querySelector<HTMLElement>(`[data-column-id="${CSS.escape(id)}"]`)
    if (cell === null) throw new Error(`${PREFIX} the cell ${position.column} is not rendered.`)
    return cell
  }

  async #pointOf(to: DragTarget): Promise<DragPoint> {
    if ('x' in to) return to
    const box = (await this.#cellAt(to)).getBoundingClientRect()
    return { x: box.left + box.width / 2, y: box.top + box.height / 2 }
  }

  async #rowElement(rowIndex: number): Promise<HTMLElement> {
    const rowAria = rowIndex + (await this.headerRowCount()) + 1
    const row = gridElement(this._scope).querySelector<HTMLElement>(
      `.lt-body [role="row"][aria-rowindex="${rowAria}"]`,
    )
    if (row === null) throw new Error(`${PREFIX} row ${rowIndex} is not rendered.`)
    return row
  }

  #rowGroup(index: number): Selector[] {
    return [...this._scope, nth(role('rowgroup'), index)]
  }

  #bodyRows(): Query {
    return createQuery(this._env, this.#rowGroup(1), role('row'))
  }

  /** The rows of the third rowgroup (the grand total row), or 0 when it is not there. */
  async #footerRowCount(): Promise<number> {
    const groups = await createQuery(this._env, this._scope, role('rowgroup')).count()
    return groups > 2 ? createQuery(this._env, this.#rowGroup(2), role('row')).count() : 0
  }

  async #columnId(column: string): Promise<string | undefined> {
    const byId = await this.headerCells.filter(
      async header => (await header.attribute('data-column-id')) === column,
    )
    if (byId.length > 0) return column
    const byText = await only(
      this.headerCells,
      async header => (await headerName(header)) === column,
      `column "${column}"`,
    )
    return (await byText?.attribute('data-column-id')) ?? undefined
  }

  #findActive(): Promise<LocatedCell | undefined> {
    return this.#findCell(async cell => (await cell.attribute('tabindex')) === '0')
  }

  async #findCell(
    match: (cell: Query) => Promise<boolean>,
    rowAria?: number,
  ): Promise<LocatedCell | undefined> {
    const rows = await this.#bodyRows().all()
    for (const [index, row] of rows.entries()) {
      const aria = Number(await row.attribute('aria-rowindex'))
      if (rowAria !== undefined && aria !== rowAria) continue
      // The row number cells are row headers (contract section 11).
      const cells = CELL_ROLES.map(kind =>
        createQuery(this._env, [...this.#rowGroup(1), nth(role('row'), index)], role(kind)),
      )
      for (const cell of (await Promise.all(cells.map(query => query.all()))).flat()) {
        if (await match(cell)) {
          return {
            row,
            cell,
            rowAria: aria,
            columnId: (await cell.attribute('data-column-id')) ?? '',
          }
        }
      }
    }
    return undefined
  }
}
