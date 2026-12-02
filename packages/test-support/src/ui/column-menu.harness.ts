import { ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { ConditionFilterHarness } from './condition-filter.harness.ts'
import { MenuHarness } from './menu.harness.ts'
import { SetFilterHarness } from './set-filter.harness.ts'
import { focused, page, PREFIX, scopeOf, sendKey } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * The column menu button ("{column} column menu") and its menu. In a grid, give the grid
 * harness as the parent: `ColumnMenuHarness.named(env, 'Amount', grid)`. The menu and the
 * "Filter…" popover render outside the grid, so they are found from the root.
 */
@Harness({ host: role('button') })
export class ColumnMenuHarness extends ComponentHarness {
  #column = ''

  /** The menu button of the column with this header text. */
  static named<T extends ColumnMenuHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const menu = new this(env, parentScope)
    menu._scope = [...parentScope, role('button', { name: `${column} column menu` })]
    ;(menu as ColumnMenuHarness).#column = column
    return menu
  }

  /** False when the button is not a tab stop (`tabindex=-1`, in a grid). */
  async isTabStop(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) !== '-1'
  }

  /** The `aria-haspopup` of the button. */
  async popup(): Promise<string | null> {
    return this.self.attribute('aria-haspopup')
  }

  /** True when the button has the focus (in-page only). */
  async isFocused(): Promise<boolean> {
    return focused()?.getAttribute('aria-label') === `${this.#column} column menu`
  }

  /**
   * Opens the menu with Enter, as the APG menu button does. It sends only the `keydown`: a key
   * press also clicks a button, and the click closes the menu again (in-page only).
   */
  async open(): Promise<MenuHarness> {
    const button = this.#button()
    if (button === undefined) await this.self.waitFor('visible')
    else sendKey(button, 'Enter')
    const menu = this.menu()
    await menu.self.waitFor('visible')
    return menu
  }

  /**
   * Presses a key on the header cell of the button, for example F2: the grid then moves the
   * focus to the button (in-page only).
   */
  async pressOnHeader(key: string): Promise<void> {
    const header = this.#button()?.closest('[role="columnheader"]')
    if (!header) throw new Error(`${PREFIX} the button of "${this.#column}" is not in a header.`)
    sendKey(header, key)
    await this.self.waitFor('visible')
  }

  #button(): HTMLElement | undefined {
    return [...page().querySelectorAll<HTMLElement>('button')].find(
      el => el.getAttribute('aria-label') === `${this.#column} column menu`,
    )
  }

  /** The open menu. */
  menu(): MenuHarness {
    return new MenuHarness(this._env)
  }

  /** Opens the menu and selects the item with this text. */
  async choose(item: string): Promise<void> {
    await (await this.open()).choose(item)
  }

  /** The condition filter in the "Filter…" popover. */
  conditionFilter(): ConditionFilterHarness {
    return ConditionFilterHarness.named(this._env, this.#column, [role('dialog')])
  }

  /** The set filter in the "Filter…" popover. */
  setFilter(): SetFilterHarness {
    return SetFilterHarness.named(this._env, this.#column, [role('dialog')])
  }

  /** True when the "Filter…" popover is open. */
  async isFilterOpen(): Promise<boolean> {
    return (await createQuery(this._env, [], role('dialog')).count()) > 0
  }
}
