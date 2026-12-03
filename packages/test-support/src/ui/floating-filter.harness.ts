import { ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { scopeOf } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * A floating filter: the text input "Filter {column}" (in the floating row of a grid, or on its
 * own). A number or date column takes an op prefix: `>= 10`. In a grid, give the grid harness
 * as the parent: `FloatingFilterHarness.named(env, 'Total', grid)`.
 */
@Harness({ host: role('textbox') })
export class FloatingFilterHarness extends ComponentHarness {
  /** The floating filter of the column with this header text. */
  static named<T extends FloatingFilterHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const filter = new this(env, parentScope)
    filter._scope = [...parentScope, role('textbox', { name: `Filter ${column}` })]
    return filter
  }

  /** Types the filter text, for example `>= 400`. An empty text removes the filter. */
  async enter(text: string): Promise<void> {
    await this.self.fill(text)
  }

  /** The text that the input shows: the current filter, when it is one condition. */
  async value(): Promise<string> {
    return this.self.inputValue()
  }

  /** False when the input is not a tab stop (`tabindex=-1`, in a grid). */
  async isTabStop(): Promise<boolean> {
    return (await this.self.attribute('tabindex')) !== '-1'
  }
}
