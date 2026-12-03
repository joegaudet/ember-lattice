import { ComponentHarness, Harness, nth, role } from '@harnessed-ts/core'
import type { EnvConfig, Selector } from '@harnessed-ts/core'
import { ConditionFilterHarness } from './condition-filter.harness.ts'
import { SetFilterHarness } from './set-filter.harness.ts'
import { scopeOf } from './dom.ts'
import type { Parent } from './dom.ts'

/**
 * A multi filter: a text condition and a set filter on one column. The filter and its two parts
 * all have the name "Filter {column}", so this harness takes the outer group, and each part
 * finds its own controls in it. Use `MultiFilterHarness.named(env, 'City', parent)`.
 */
@Harness({ host: role('group') })
export class MultiFilterHarness extends ComponentHarness {
  /** The multi filter of the column with this header text. */
  static named<T extends MultiFilterHarness>(
    this: new (env: EnvConfig, parentScope?: readonly Selector[]) => T,
    env: EnvConfig,
    column: string,
    parent: Parent = [],
  ): T {
    const parentScope = scopeOf(parent)
    const filter = new this(env, parentScope)
    // The outer group comes first in the document order.
    filter._scope = [...parentScope, nth(role('group', { name: `Filter ${column}` }), 0)]
    return filter
  }

  /** The text condition part. */
  condition(): ConditionFilterHarness {
    const part = new ConditionFilterHarness(this._env, this._parentScope)
    part._scope = this._scope
    return part
  }

  /** The set filter part. */
  set(): SetFilterHarness {
    const part = new SetFilterHarness(this._env, this._parentScope)
    part._scope = this._scope
    return part
  }
}
