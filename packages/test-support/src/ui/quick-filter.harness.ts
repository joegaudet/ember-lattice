import { ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { scopeOf } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * The quick filter: one search input over all columns. The default name is "Search all
 * columns"; give the `@label` of the input to `QuickFilterHarness.named(env, label)`.
 */
@Harness({ host: role('searchbox') })
export class QuickFilterHarness extends ComponentHarness {
  /** The quick filter with this accessible name. */
  static named<T extends QuickFilterHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    label = 'Search all columns',
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const filter = new this(env, parentScope)
    filter._scope = [...parentScope, role('searchbox', { name: label })]
    return filter
  }

  /** Types the search text. The driver waits for the debounce (a test waiter holds it). */
  async search(text: string): Promise<void> {
    await this.self.fill(text)
  }

  async value(): Promise<string> {
    return this.self.inputValue()
  }

  /** The accessible name (`aria-label`). */
  async label(): Promise<string | null> {
    return this.self.attribute('aria-label')
  }
}
