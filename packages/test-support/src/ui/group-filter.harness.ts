import { ByRole, ComponentHarness, Harness, role } from '@harnessed-ts/core'
import type { Query } from '@harnessed-ts/core'
import { ConditionFilterHarness } from './condition-filter.harness.ts'
import { SetFilterHarness } from './set-filter.harness.ts'

/**
 * The group filter (`role=group`, "Group filter"): the filter of a source column of a group
 * column, with a select ("Filter column") when there is more than one source column.
 */
@Harness({ host: role('group', { name: 'Group filter' }) })
export class GroupFilterHarness extends ComponentHarness {
  @ByRole('combobox', { name: 'Filter column' }) private accessor columnSelect!: Query

  /** True when there is a select of the source column. */
  async hasColumnChoice(): Promise<boolean> {
    return (await this.columnSelect.count()) > 0
  }

  /** The ID of the selected source column. */
  async sourceColumn(): Promise<string> {
    return this.columnSelect.inputValue()
  }

  /** Selects the source column with this ID. */
  async chooseColumn(id: string): Promise<void> {
    await this.columnSelect.selectOption(id)
  }

  /** The condition filter of the source column with this header text. */
  conditionFilter(column: string): ConditionFilterHarness {
    return ConditionFilterHarness.named(this._env, column, this)
  }

  /** The set filter of the source column with this header text. */
  setFilter(column: string): SetFilterHarness {
    return SetFilterHarness.named(this._env, column, this)
  }
}
