import { ComponentHarness, createQuery, Harness, label, nth, role } from '@harnessed-ts/core'
import type { EnvConfig, Query, Selector } from '@harnessed-ts/core'
import { PREFIX } from './dom.ts'

/** The last match: the actions of a group come after the parts of its nested groups. */
async function own(query: Query): Promise<Query> {
  return query.last()
}

/** A condition of the advanced filter builder. Get it from `AdvancedFilterHarness.condition()`. */
@Harness({ host: role('group', { name: 'Condition' }) })
export class FilterConditionHarness extends ComponentHarness {
  #control(selector: Selector): Query {
    return createQuery(this._env, this._scope, selector)
  }

  /** Selects the column with this ID. */
  async setColumn(id: string): Promise<void> {
    await this.#control(role('combobox', { name: 'Column' })).selectOption(id)
  }

  /** Selects the op (`contains`, `lt`, `eq`, ...). */
  async setOp(op: string): Promise<void> {
    await this.#control(role('combobox', { name: 'Condition' })).selectOption(op)
  }

  async enter(value: string): Promise<void> {
    await this.#control(label('Value')).fill(value)
  }

  /** Types the end of a `between` range. */
  async enterTo(value: string): Promise<void> {
    await this.#control(label('Value to')).fill(value)
  }

  async remove(): Promise<void> {
    await this.#control(role('button', { name: 'Remove condition' })).click()
  }
}

/** A group (AND or OR) of the advanced filter builder. Get it from `AdvancedFilterHarness.group()`. */
@Harness({ host: role('group') })
export class FilterGroupHarness extends ComponentHarness {
  #button(name: string): Query {
    return createQuery(this._env, this._scope, role('button', { name }))
  }

  /** Selects the join: `and` or `or`. */
  async setJoin(join: 'and' | 'or'): Promise<void> {
    await createQuery(this._env, this._scope, role('combobox', { name: 'Join' }))
      .first()
      .selectOption(join)
  }

  async addCondition(): Promise<void> {
    await (await own(this.#button('Add condition'))).click()
  }

  async addGroup(): Promise<void> {
    await (await own(this.#button('Add group'))).click()
  }

  /** False at the deepest level: a group 3 deep cannot have a group. */
  async canAddGroup(): Promise<boolean> {
    return (await own(this.#button('Add group'))).isEnabled()
  }

  /** Removes the group (not the root group). */
  async remove(): Promise<void> {
    await (await own(this.#button('Remove group'))).click()
  }
}

/**
 * The advanced filter builder (`role=form`, "Advanced filter"). A group or a condition is
 * found by its path (`data-path`): `root`, `0`, `1.0`, `1.1.0`.
 */
@Harness({ host: role('form', { name: 'Advanced filter' }) })
export class AdvancedFilterHarness extends ComponentHarness {
  /** The scope of the `role=group` element with this `data-path`. */
  async #at(path: string): Promise<Selector[]> {
    const groups = createQuery(this._env, this._scope, role('group'))
    const paths = await groups.map(group => group.attribute('data-path'))
    const index = paths.indexOf(path)
    if (index < 0) throw new Error(`${PREFIX} the builder has no part at "${path}".`)
    return [...this._scope, nth(role('group'), index)]
  }

  /** The group at this path. The root group is `root`. */
  async group(path: string): Promise<FilterGroupHarness> {
    return this.#make(FilterGroupHarness, await this.#at(path))
  }

  /** The condition at this path, for example `1.0`. */
  async condition(path: string): Promise<FilterConditionHarness> {
    return this.#make(FilterConditionHarness, await this.#at(path))
  }

  /** Clicks "Apply": it writes the tree to the table and calls `@onApply`. */
  async apply(): Promise<void> {
    await createQuery(this._env, this._scope, role('button', { name: 'Apply' })).click()
  }

  /** Clicks "Clear": it removes all the parts and the filter. */
  async clear(): Promise<void> {
    await createQuery(this._env, this._scope, role('button', { name: 'Clear' })).click()
  }

  #make<T extends ComponentHarness>(
    Kind: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    scope: Selector[],
  ): T {
    const part = new Kind(this._env, this._scope)
    part._scope = scope
    return part
  }
}
