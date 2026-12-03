import { ByRole, ComponentHarness, createQuery, Harness, role } from '@harnessed-ts/core'
import type { Query } from '@harnessed-ts/core'
import { ColumnsPanelHarness } from './columns-panel.harness.ts'
import { ConditionFilterHarness } from './condition-filter.harness.ts'
import { SetFilterHarness } from './set-filter.harness.ts'

export type SideBarPanelName = 'Columns' | 'Filters'

/**
 * The filters panel of the side bar (the open `role=tabpanel`): a filter for each column that
 * can filter. Get it from `SideBarHarness.filters()`.
 */
@Harness({ host: role('tabpanel') })
export class FiltersPanelHarness extends ComponentHarness {
  /** The condition filter (text, number, date, BigInt, typed) of a column. */
  conditionFilter(column: string): ConditionFilterHarness {
    return ConditionFilterHarness.named(this._env, column, this)
  }

  /** The set filter of a column. */
  setFilter(column: string): SetFilterHarness {
    return SetFilterHarness.named(this._env, column, this)
  }

  /** True when the panel has a filter of this column. */
  async hasFilter(column: string): Promise<boolean> {
    const group = createQuery(this._env, this._scope, role('group', { name: `Filter ${column}` }))
    return (await group.count()) > 0
  }
}

/**
 * The side bar: a tab list ("Tool panels") with the Columns and Filters tabs, and the open
 * panel. The side bar root has no role, so the panel is found in the parent scope: give the
 * side bar a parent when a page has other tab panels.
 */
@Harness({ host: role('tablist') })
export class SideBarHarness extends ComponentHarness {
  @ByRole('tab') private accessor tabList!: Query

  /** The accessible name of the tab list. */
  async label(): Promise<string | null> {
    return this.self.attribute('aria-label')
  }

  /** The tab names, in order. */
  async tabs(): Promise<string[]> {
    return this.tabList.map(tab => tab.text())
  }

  /** Clicks a tab. A click on the tab of the open panel closes it. */
  async toggle(panel: SideBarPanelName): Promise<void> {
    await createQuery(this._env, this._scope, role('tab', { name: panel })).click()
  }

  /** The name of the open panel, or `null` when all are closed. */
  async openPanel(): Promise<SideBarPanelName | null> {
    if ((await createQuery(this._env, this._parentScope, role('tabpanel')).count()) === 0) {
      return null
    }
    const open = await this.tabList.filter(
      async tab => (await tab.attribute('aria-selected')) === 'true',
    )
    return open[0] ? ((await open[0].text()) as SideBarPanelName) : null
  }

  /** The columns panel in the open tab panel. */
  columns(): ColumnsPanelHarness {
    return new ColumnsPanelHarness(this._env, [...this._parentScope, role('tabpanel')])
  }

  /** The filters panel (the open tab panel). */
  filters(): FiltersPanelHarness {
    return new FiltersPanelHarness(this._env, this._parentScope)
  }
}
