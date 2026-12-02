import { ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import { elementWithRole, PREFIX, visibleText } from './dom.ts'

const ITEM_ROLES = ['menuitem', 'menuitemcheckbox', 'menuitemradio'] as const

/**
 * An open APG menu (`role=menu`): the column menu or the cell context menu. A Joinery menu
 * renders outside the grid, so this harness finds it from the root by default.
 */
@Harness({ host: role('menu') })
export class MenuHarness extends ComponentHarness {
  /** True when a menu is open. */
  async isOpen(): Promise<boolean> {
    return (await this.count()) > 0
  }

  /** The text of each item, in order. The item roles mix, so this reads the page (in-page only). */
  async items(): Promise<string[]> {
    await this.self.waitFor('visible')
    const menu = elementWithRole(this._scope, 'menu')
    return [...menu.querySelectorAll('[role^="menuitem"]')].map(visibleText)
  }

  /** Selects the item with this text. */
  async choose(name: string): Promise<void> {
    for (const kind of ITEM_ROLES) {
      const item = createQuery(this._env, this._scope, role(kind, { name }))
      if ((await item.count()) === 1) return item.click()
    }
    throw new Error(`${PREFIX} the menu has no item "${name}".`)
  }
}
