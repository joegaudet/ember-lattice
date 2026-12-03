import { Harness, role } from '@harnessed-ts/core'
import type { CellHarness, GridHarness } from '../grid.harness.ts'
import { MenuHarness } from './menu.harness.ts'
import { elementWithRole, focused, PREFIX } from './dom.ts'

/**
 * The cell context menu ("Cell actions"). Open it with `openOn(cell)` (a right click) or with
 * Shift+F10 on the active cell (`grid.press('F10', { shiftKey: true })`). It is a `MenuHarness`.
 */
@Harness({ host: role('menu', { name: 'Cell actions' }) })
export class ContextMenuHarness extends MenuHarness {
  /** A right click on a cell: it focuses the cell, then sends `contextmenu` at its center. */
  async openOn(cell: CellHarness): Promise<void> {
    await cell.focus()
    const target = focused()
    if (target === null) throw new Error(`${PREFIX} the cell took no focus.`)
    const box = target.getBoundingClientRect()
    target.dispatchEvent(
      new MouseEvent('contextmenu', {
        bubbles: true,
        cancelable: true,
        composed: true,
        button: 2,
        clientX: Math.round(box.left + box.width / 2),
        clientY: Math.round(box.top + box.height / 2),
      }),
    )
    await this.self.waitFor('visible')
  }

  /** Shift+F10 on the active cell of the grid (the APG key for a context menu). */
  async openWithKeys(grid: GridHarness): Promise<void> {
    await grid.press('F10', { shiftKey: true })
    await this.self.waitFor('visible')
  }

  /** True when the menu element is in a grid (the menu must render outside it). */
  async isInGrid(): Promise<boolean> {
    return elementWithRole(this._scope).closest('[role="grid"], [role="treegrid"]') !== null
  }
}
