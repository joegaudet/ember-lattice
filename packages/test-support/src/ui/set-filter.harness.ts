import { ByRole, ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import { ListHarness } from '../list.harness.ts'
import { scopeOf } from './dom.ts'
import type { Parent } from './dom.ts'

/** The ID of the "(Blanks)" value of a set filter. */
export const BLANKS_ID = '__blank__'

/**
 * A set filter (`role=group`, "Filter {column}"): a search, "Select all", and the values in a
 * multi-select listbox ("Values"). The values list is virtual, so the reads see the rendered
 * values only. Use `SetFilterHarness.named(env, 'City', parent)`.
 */
@Harness({ host: role('group') })
export class SetFilterHarness extends ComponentHarness {
  @ByRole('searchbox', { name: 'Search values' }) private accessor searchInput!: Query
  @ByRole('checkbox', { name: 'Select all' }) private accessor allBox!: Query

  /** The set filter of the column with this header text. */
  static named<T extends SetFilterHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const filter = new this(env, parentScope)
    filter._scope = [...parentScope, role('group', { name: `Filter ${column}` })]
    return filter
  }

  /** The values listbox, as a `ListHarness`. */
  list(): ListHarness {
    return ListHarness.named(this._env, 'Values', 'listbox', this._scope)
  }

  /** The text of each rendered value with its count, in order: `Lima (3)`, `(Blanks) (3)`. */
  async values(): Promise<string[]> {
    const options = createQuery(
      this._env,
      [...this._scope, role('listbox', { name: 'Values' })],
      role('option'),
    )
    const found = await options.map(async option => ({
      text: (await option.text()).replace(/\s+/g, ' '),
      at: Number(await option.attribute('aria-posinset')),
    }))
    return found.sort((a, b) => a.at - b.at).map(value => value.text)
  }

  /** The IDs of the rendered values that are selected. `BLANKS_ID` is "(Blanks)". */
  async selectedIds(): Promise<string[]> {
    return this.list().selectedIds()
  }

  /** The IDs of the rendered values, in order. */
  async renderedIds(): Promise<string[]> {
    return this.list().renderedItemIds()
  }

  /** Selects or clears the value with this ID. */
  async toggle(id: string): Promise<void> {
    await this.list().item(id).click()
  }

  /** Clicks "Select all": it selects or clears all the values that the search shows. */
  async toggleAll(): Promise<void> {
    await this.allBox.click()
  }

  /** The state of "Select all": `true`, `false` or `mixed`. */
  async allState(): Promise<'true' | 'false' | 'mixed'> {
    return ((await this.allBox.attribute('aria-checked')) ?? 'false') as 'true' | 'false' | 'mixed'
  }

  /** Types in the search of the values. */
  async search(text: string): Promise<void> {
    await this.searchInput.fill(text)
  }
}
