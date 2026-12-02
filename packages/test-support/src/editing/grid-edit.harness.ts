import { createQuery, Harness, label, role } from '@harnessed-ts/core'
import type { BoundingBox, Query } from '@harnessed-ts/core'
import { CellEditorHarness } from '../editing.harness.ts'
import { GridHarness } from '../grid.harness.ts'
import type { Modifiers } from '../grid.harness.ts'
import { byLabel, dragFillHandle, PREFIX, pageDocument, sendClipboard } from '../in-page.ts'
import type { ClipboardResult } from '../in-page.ts'

/**
 * A Lattice grid with `@editing` (an `EditController` from `@ember-lattice/editing`). Use
 * `GridEditHarness.named(env, label)`. It has all of `GridHarness`, and the edit actions: an edit
 * of one cell, the clipboard, the fill handle, undo and redo, and the edit announcements. The
 * open editor control is found by its accessible name: the label of its column header.
 *
 * The clipboard, the fill handle and the editor box need an in-page driver
 * (`@harnessed-ts/ember`, `@harnessed-ts/dom`).
 */
@Harness({ host: role('grid') })
export class GridEditHarness extends GridHarness {
  /** The `CellEditorHarness` of this grid: the state, the errors and the keys of the open editor. */
  cellEditor(): CellEditorHarness {
    return CellEditorHarness.named(this._env, this.#name(), this._parentScope)
  }

  /** The open editor control of a column: the control whose name is the column header label. */
  editor(column: string): Query {
    return createQuery(this._env, this._parentScope, label(this.#headerLabel(column)))
  }

  /** Moves the focus to the cell and presses a key: `Enter` or `F2` opens the editor. */
  async openEditor(rowIndex: number, column: string, key = 'Enter'): Promise<void> {
    const cell = this.cell(rowIndex, column)
    await cell.focus()
    await cell.self.press(key)
  }

  /** Opens the editor of the cell, types the value and presses Enter. */
  async edit(rowIndex: number, column: string, value: string): Promise<void> {
    await this.openEditor(rowIndex, column)
    await this.editor(column).fill(value)
    await this.editor(column).press('Enter')
  }

  /** True while the editor of one cell is open (`.lt-editor` in the grid overlay). */
  async isEditorOpen(): Promise<boolean> {
    return this.#editorBox() !== null
  }

  /** The edit mode of the open editor: `inline` (over the cell) or `popup` (under the cell). */
  async editorMode(): Promise<string | null> {
    return this.#openEditor().getAttribute('data-lt-edit-mode')
  }

  /** The box of the open editor, in the viewport. */
  async editorBounds(): Promise<BoundingBox> {
    const box = this.#openEditor().getBoundingClientRect()
    return { x: box.x, y: box.y, width: box.width, height: box.height }
  }

  /** True when the cell of the open editor is out of the view (the editor is clipped). */
  async isEditorOffscreen(): Promise<boolean> {
    return this.#openEditor().hasAttribute('data-lt-offscreen')
  }

  /** True when the cell has the focus. */
  async isFocused(rowIndex: number, column: string): Promise<boolean> {
    return pageDocument().activeElement === this.#cellElement(rowIndex, column)
  }

  /** The rendered cells in a range (`aria-selected=true`), as `row:column`, in DOM order. */
  async rangeCells(): Promise<string[]> {
    const headerRows = this.#headerRows()
    return [
      ...this.#grid().querySelectorAll('.lt-body [role="gridcell"][aria-selected="true"]'),
    ].map(
      cell =>
        `${Number(cell.closest('[role="row"]')?.getAttribute('aria-rowindex')) - headerRows - 1}:${cell.getAttribute('data-column-id')}`,
    )
  }

  /** The computed style of a cell, for the range colors of the theme. */
  async cellStyle(rowIndex: number, column: string): Promise<CSSStyleDeclaration> {
    return getComputedStyle(this.#cellElement(rowIndex, column))
  }

  /** A mouse press on a cell, with modifiers: Shift extends the range, Ctrl adds a range. */
  async mouseDown(rowIndex: number, column: string, modifiers: Modifiers = {}): Promise<void> {
    this.#cellElement(rowIndex, column).dispatchEvent(
      new MouseEvent('mousedown', { bubbles: true, cancelable: true, button: 0, ...modifiers }),
    )
    await this.self.waitFor('visible')
  }

  /** True when the grid holds the row while it is out of the view: its editor is open (`data-held`). */
  async isRowHeld(rowIndex: number): Promise<boolean> {
    const row = this.#grid().querySelector(
      `.lt-body [role="row"][aria-rowindex="${rowIndex + this.#headerRows() + 1}"]`,
    )
    return row?.hasAttribute('data-held') ?? false
  }

  /** True when the open editor control of the column has the focus. */
  async isEditorFocused(column: string): Promise<boolean> {
    return pageDocument().activeElement?.getAttribute('aria-label') === this.#headerLabel(column)
  }

  /** The text of the edit announcement in the grid live region. */
  async editMessage(): Promise<string> {
    return this.#live('edit')
  }

  /** The text of the grid message in the live region: for example a refused paste. */
  async liveMessage(): Promise<string> {
    return this.#live('message')
  }

  /** A copy of the range of the active cell, as Ctrl+C does. */
  async copy(): Promise<ClipboardResult> {
    return this.#clipboard('copy')
  }

  /** A cut of the range of the active cell, as Ctrl+X does. */
  async cut(): Promise<ClipboardResult> {
    return this.#clipboard('cut')
  }

  /**
   * A paste of the text (TSV), as Ctrl+V does. With a cell, a click first makes it the active
   * cell and the range. With no cell, the paste goes to the element with the focus.
   */
  async paste(text: string, at?: { rowIndex: number; column: string }): Promise<ClipboardResult> {
    if (at) await this.cell(at.rowIndex, at.column).click()
    return this.#clipboard('paste', text)
  }

  /** Drags the fill handle of the range to the cell, and drops it there. */
  async dragFill(rowIndex: number, column: string): Promise<void> {
    dragFillHandle(this.#grid(), await this.cell(rowIndex, column).self.boundingBox())
    await this.self.waitFor('visible')
  }

  /**
   * The fill handle: the cell that shows it, and whether a reader skips it (`aria-hidden`).
   * Null when the grid shows none. More than one handle is an error.
   */
  async fillHandle(): Promise<{ rowIndex: number; column: string; hidden: boolean } | null> {
    const handles = this.#grid().querySelectorAll('.lt-fill-handle')
    if (handles.length > 1)
      throw new Error(`${PREFIX} the grid shows ${handles.length} fill handles.`)
    const handle = handles[0]
    const cell = handle?.closest('[data-column-id]')
    if (!handle || !cell) return null
    const row = Number(cell.closest('[role="row"]')?.getAttribute('aria-rowindex'))
    return {
      rowIndex: row - this.#headerRows() - 1,
      column: cell.getAttribute('data-column-id') ?? '',
      hidden: handle.getAttribute('aria-hidden') === 'true',
    }
  }

  /** Shift and an arrow key on the active cell: the range grows. */
  async extend(key: 'ArrowUp' | 'ArrowDown' | 'ArrowLeft' | 'ArrowRight'): Promise<void> {
    await this.press(key, { shiftKey: true })
  }

  /** Ctrl+Z on the active cell. */
  async undo(): Promise<void> {
    await this.press('z', { ctrlKey: true })
  }

  /** Ctrl+Y on the active cell, or Ctrl+Shift+Z with `{ shift: true }`. */
  async redo(options: { shift?: boolean } = {}): Promise<void> {
    if (options.shift) await this.press('z', { ctrlKey: true, shiftKey: true })
    else await this.press('y', { ctrlKey: true })
  }

  async #clipboard(type: 'copy' | 'cut' | 'paste', text?: string): Promise<ClipboardResult> {
    const result = sendClipboard(type, text)
    await this.self.waitFor('visible')
    return result
  }

  #live(part: string): string {
    const root = this.#grid().closest('.lt-grid-root')
    return root?.querySelector(`.lt-live [data-live="${part}"]`)?.textContent?.trim() ?? ''
  }

  #headerRows(): number {
    return this.#grid().querySelectorAll('[role="rowgroup"]:first-of-type [role="row"]').length
  }

  /** The rendered body cell at a 0-based data row; `column` is a column ID or a header label. */
  #cellElement(rowIndex: number, column: string): HTMLElement {
    const headers = [...this.#grid().querySelectorAll('[role="columnheader"]')]
    const id =
      headers
        .find(el => el.getAttribute('data-column-id') === column)
        ?.getAttribute('data-column-id') ??
      headers.find(el => el.textContent?.trim() === column)?.getAttribute('data-column-id')
    const row = this.#grid().querySelector(
      `.lt-body [role="row"][aria-rowindex="${rowIndex + this.#headerRows() + 1}"]`,
    )
    const cell = id
      ? row?.querySelector<HTMLElement>(`:scope > [data-column-id="${CSS.escape(id)}"]`)
      : null
    if (!cell) throw new Error(`${PREFIX} the cell ${rowIndex} ${column} is not rendered.`)
    return cell
  }

  #name(): string {
    const host = this._scope.findLast(selector => selector.type === 'role')
    const name = host?.type === 'role' ? host.options?.name : undefined
    if (name === undefined || name instanceof RegExp)
      throw new Error(`${PREFIX} use GridEditHarness.named().`)
    return name
  }

  #grid(): HTMLElement {
    return byLabel('grid', this.#name())
  }

  /** The label text of a column header, from its `data-column-id` or its label. */
  #headerLabel(column: string): string {
    const headers = [...this.#grid().querySelectorAll('[role="columnheader"]')]
    const header =
      headers.find(el => el.getAttribute('data-column-id') === column) ??
      headers.find(el => el.textContent?.trim() === column)
    if (header === undefined) throw new Error(`${PREFIX} the grid has no column "${column}".`)
    return header.textContent?.trim() ?? ''
  }

  #editorBox(): HTMLElement | null {
    return (
      this.#grid().closest('.lt-grid-root')?.querySelector<HTMLElement>('.lt-overlay .lt-editor') ??
      null
    )
  }

  /**
   * shortcut: the editor box (`.lt-editor`) has no role or name, so it is found by its class in
   * the grid overlay; find it by role when the grid gives it one.
   */
  #openEditor(): HTMLElement {
    const box = this.#editorBox()
    if (box === null) throw new Error(`${PREFIX} the grid has no open editor.`)
    return box
  }
}
