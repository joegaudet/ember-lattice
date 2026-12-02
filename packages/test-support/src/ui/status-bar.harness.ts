import { ComponentHarness, Harness, nth, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { elementWithRole, page } from './dom.ts'
import { uiName } from './names.ts'

export type StatusStat = 'total' | 'filtered' | 'selected'

const clean = (text: string | null) => (text ?? '').replace(/\s+/g, ' ').trim()

/**
 * The status bar (`role=status`, "Grid status"): the total, filtered and selected row counts,
 * and the panels in its block. With two status bars on a page, give the 0-based `index`. The
 * count reads find the parts in the page (in-page only).
 */
@Harness({ host: role('status') })
export class StatusBarHarness extends ComponentHarness {
  constructor(env: EnvConfig, parentScope: readonly Selector[] = []) {
    super(env, parentScope)
    this._scope = [...parentScope, role('status', { name: uiName('ui.statusBar.label') })]
  }

  /** The status bar at this 0-based index in the page. */
  static at<T extends StatusBarHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    index: number,
  ): T {
    const bar = new this(env)
    bar._scope = [nth(bar._scope[0]!, index)]
    return bar
  }

  #index(): number {
    return this._scope[this._scope.length - 1]!.nth ?? 0
  }

  #bar(): HTMLElement {
    const name = uiName('ui.statusBar.label')
    const bars = [...page().querySelectorAll<HTMLElement>('[role="status"]')].filter(
      el => el.getAttribute('aria-label') === name,
    )
    return bars[this.#index()] ?? elementWithRole([role('status', { name })])
  }

  /** The text of the status bar, with the spaces collapsed. */
  async text(): Promise<string> {
    return clean(this.#bar().textContent)
  }

  /** The text of one count ("Total: 20"), or `null` when it does not show. */
  async stat(name: StatusStat): Promise<string | null> {
    const part = this.#bar().querySelector(`[data-stat="${name}"]`)
    return part === null ? null : clean(part.textContent)
  }

  async total(): Promise<string | null> {
    return this.stat('total')
  }

  async filtered(): Promise<string | null> {
    return this.stat('filtered')
  }

  async selected(): Promise<string | null> {
    return this.stat('selected')
  }
}
