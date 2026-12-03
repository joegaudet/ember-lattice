import { ChildHarness, ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { Query } from '@harnessed-ts/core'
import { QuickFilterHarness } from './quick-filter.harness.ts'

/**
 * The toolbar (`role=toolbar`): the quick filter, the density radio group, and the buttons in
 * its export block. With two toolbars, use `nth(index)`.
 */
@Harness({ host: role('toolbar') })
export class ToolbarHarness extends ComponentHarness {
  @ChildHarness(QuickFilterHarness) accessor quickFilter!: QuickFilterHarness

  /** The accessible name (`aria-label`). */
  async label(): Promise<string | null> {
    return this.self.attribute('aria-label')
  }

  /** The text of each density radio, in order. */
  async densities(): Promise<string[]> {
    return this.#radios().map(radio => radio.text())
  }

  /** The text of the checked density radio. */
  async density(): Promise<string> {
    const checked = await this.#radios().filter(
      async radio => (await radio.attribute('aria-checked')) === 'true',
    )
    return checked[0] ? checked[0].text() : ''
  }

  /** Checks the density radio with this text ("Compact", "Normal", "Comfortable"). */
  async setDensity(name: string): Promise<void> {
    await createQuery(this._env, this._scope, role('radio', { name })).click()
  }

  /** True when the toolbar has a button with this name (for example from the export block). */
  async hasButton(name: string): Promise<boolean> {
    return (await createQuery(this._env, this._scope, role('button', { name })).count()) > 0
  }

  #radios(): Query {
    return createQuery(this._env, [...this._scope, role('radiogroup')], role('radio'))
  }
}
